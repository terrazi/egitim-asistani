import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:llamadart/llamadart.dart' as llama;

import '../core/load_guard.dart';
import '../core/system_channel.dart';
import '../rag/cloud_engines.dart' show EngineError;
import '../rag/embedder.dart';
import '../rag/llm_engine.dart';

/// llama.cpp (llamadart) ile telefonda çalışan dil modeli (GGUF).
///
/// llamadart yerel çağrıları ayrı bir isolate'te yürütür; üretim sürerken
/// arayüz donmaz. Model ilk kullanımda yüklenir ve [release] ile bırakılır.
class LlamaLlmEngine implements LlmEngine {
  LlamaLlmEngine({
    required this.modelPath,
    required this.displayName,
    this.contextSize = 4096,
    this.threads = 4,
    this.guard,
    this.gpu = false,
  });

  final String modelPath;
  final String displayName;
  final int contextSize;
  final int threads;

  /// Ekran kartıyla hızlandırma (iPhone'da Metal). Açılamazsa işlemciyle çalışır.
  final bool gpu;

  /// Bellek yetmezliğinden kapanmayı izler (bkz. [LoadGuard]).
  final LoadGuard? guard;

  /// [LoadGuard] içindeki adı.
  static const guardName = 'dil';

  llama.LlamaEngine? _engine;
  Future<llama.LlamaEngine>? _loading;
  int _active = 0;

  @override
  String get name => displayName;

  /// Model bellekte mi.
  bool get loaded => _engine != null;

  /// Yükleniyor ya da cevap üretiyor (bu sırada bellekten bırakılmaz).
  bool get busy => _active > 0 || _loading != null;

  Future<llama.LlamaEngine> _ensure() {
    final e = _engine;
    if (e != null) return Future.value(e);
    return _loading ??= _load();
  }

  Future<llama.LlamaEngine> _load() async {
    try {
      final g = guard;
      return g == null ? await _open() : await g.run(guardName, _open);
    } finally {
      _loading = null;
    }
  }

  Future<llama.LlamaEngine> _open() async {
    if (gpu) {
      try {
        return await _openOn(llama.ComputeDevice.gpu);
      } catch (e) {
        debugPrint('Ekran kartıyla açılamadı, işlemciyle açılıyor: $e');
      }
    }
    return _openOn(llama.ComputeDevice.cpu);
  }

  /// Açık modelin bağlamı (telefonda bellek sınırdaysa [contextSize]'dan küçük olabilir).
  int get context => _context > 0 ? _context : contextSize;
  int _context = 0;

  /// Telefon: model açılmadan önce boş belleğe bakılır (Android: sistemin boş belleği; iPhone: programın kapatılmadan
  /// kullanabileceği bellek, os_proc_available_memory). Bellek sınırdaysa bağlam 2048'e iner (yarı bellek); çok azsa model hiç
  /// açılmaz — yoksa telefon programı cevabın ortasında kapatıyordu (Android: "BELLEK YETMEDİ"; iPhone: sistemin bellek sınırı).
  Future<int> _fitContext() async {
    if (!Platform.isAndroid && !Platform.isIOS) return contextSize;
    int? free;
    try {
      final st = await SystemChannel.deviceStatus().timeout(const Duration(seconds: 2));
      final v = st['availRamMb'];
      if (v is num && v > 0) free = v.toInt();
    } catch (_) {}
    if (free == null) return contextSize;
    var modelMb = 0;
    try {
      modelMb = File(modelPath).lengthSync() ~/ (1024 * 1024);
    } catch (_) {}
    debugPrint('[bellek] bos bellek $free MB, dil modeli $modelMb MB');
    if (modelMb > 0 && free < modelMb ~/ 2) {
      throw EngineError('Telefonun boş belleği yerel model için yetmiyor ($free MB). Açık uygulamaları kapatıp yeniden deneyin.');
    }
    if (contextSize > 2048 && free < modelMb + 1500) {
      debugPrint('[bellek] bellek sinirda: baglam $contextSize yerine 2048');
      return 2048;
    }
    return contextSize;
  }

  Future<llama.LlamaEngine> _openOn(llama.ComputeDevice device) async {
    final engine = llama.LlamaEngine(llama.LlamaBackend());
    final began = DateTime.now();
    final ctx = await _fitContext();
    debugPrint('[bellek] dil modeli yukleniyor: $displayName ($device, $threads is parcacigi, baglam $ctx)');
    try {
      await engine.setModel(
        llama.LlamaModel(llama.ModelSource.path(modelPath)),
        params: llama.ModelParams(
          contextSize: ctx,
          device: device,
          numberOfThreads: threads,
          numberOfThreadsBatch: threads,
        ),
      );
      _engine = engine;
      _context = ctx;
      debugPrint('[bellek] dil modeli yuklendi (${DateTime.now().difference(began).inMilliseconds} ms)');
      return engine;
    } catch (e) {
      debugPrint('[bellek] dil modeli yuklenemedi: $e');
      await engine.dispose();
      rethrow;
    }
  }

  @override
  Future<void> warmUp() => _ensure();

  bool _cancelled = false;

  @override
  Stream<String> chat(
    List<ChatTurn> turns, {
    int maxTokens = 256,
    double temperature = 0.3,
    int thinkBudget = 0,
    void Function(String thought)? onThinking,
    String? grammar,
  }) async* {
    _active++;
    try {
      yield* _chat(turns,
          maxTokens: maxTokens, temperature: temperature, thinkBudget: thinkBudget, onThinking: onThinking, grammar: grammar);
    } finally {
      _active--;
    }
  }

  Stream<String> _chat(
    List<ChatTurn> turns, {
    required int maxTokens,
    required double temperature,
    required int thinkBudget,
    void Function(String thought)? onThinking,
    String? grammar,
  }) async* {
    final engine = await _ensure();
    _cancelled = false;
    final messages = [
      for (final t in turns)
        llama.LlamaChatMessage.fromText(
          role: switch (t.role) {
            TurnRole.system => llama.LlamaChatRole.system,
            TurnRole.user => llama.LlamaChatRole.user,
            TurnRole.assistant => llama.LlamaChatRole.assistant,
          },
          text: t.text,
        ),
    ];

    // Bağlam penceresine sığdır (iPhone 12 mini gibi 4 GB telefonlarda bağlam
    // 2048): istem uzunluğu kabaca tahmin edilir (Türkçe ~3 karakter/token).
    final promptTokens = turns.fold<int>(0, (n, t) => n + t.text.length) ~/ 3 + 16 * turns.length;
    final room = contextSize - promptTokens - 32;
    if (maxTokens > room) maxTokens = math.max(64, room);
    if (thinkBudget > room - maxTokens) thinkBudget = room - maxTokens;
    if (thinkBudget < 128) thinkBudget = 0;

    // Düşük sıcaklık = biçimli çıktı (soru çözücünün "A) DOĞRU - …" satırları):
    // tekrar cezası aynı kelimelerin satır satır tekrarını bozacağından kapatılır.
    final penalty = temperature < 0.25 ? 1.0 : 1.1;

    if (thinkBudget > 0) {
      // Derin düşünme: Qwen3.5 model kartındaki düşünme ayarları. Düşünme
      // bütçesi dolunca llama.cpp düşünmeyi kapatıp cevaba geçirir.
      var produced = false;
      try {
        final stream = engine.create(
          messages,
          params: llama.GenerationParams(
            maxTokens: maxTokens + thinkBudget,
            temp: 0.6,
            topK: 20,
            topP: 0.95,
            penalty: penalty == 1.0 ? 1.0 : 1.05,
            // Biçim kuralı düşünme sırasında beklemeye alınır, cevapta uygulanır.
            grammar: grammar,
            thinkingBudget: llama.ThinkingBudget(
              maxTokens: thinkBudget,
              startTag: '<think>',
              endTag: '</think>',
              forcedMessage: '\nYeterince düşündüm, şimdi cevabı yazıyorum.\n',
            ),
          ),
          enableThinking: true,
        );
        final filter = _ThinkFilter(onThinking);
        await for (final chunk in stream) {
          final thought = chunk.thinking;
          if (thought.isNotEmpty) onThinking?.call(thought);
          final text = filter.add(chunk.text);
          if (text.isNotEmpty) {
            produced = true;
            yield text;
          }
        }
        final rest = filter.flush();
        if (rest.isNotEmpty) {
          produced = true;
          yield rest;
        }
      } catch (_) {
        if (produced) rethrow;
      }
      if (produced || _cancelled) return;
      // Düşünme desteklenmedi veya bütçe cevabı yemedi: normal üretim.
    }

    Stream<llama.LlamaCompletionChunk> plain(String? g) => engine.create(
          messages,
          params: llama.GenerationParams(
            maxTokens: maxTokens,
            temp: temperature,
            topK: 40,
            topP: 0.9,
            penalty: penalty,
            grammar: g,
          ),
          enableThinking: false, // "düşünme" çıktısı yok: daha hızlı, doğrudan cevap
        );

    var produced = false;
    if (grammar != null) {
      try {
        final filter = _ThinkFilter(onThinking);
        await for (final chunk in plain(grammar)) {
          final text = filter.add(chunk.text);
          if (text.isNotEmpty) {
            produced = true;
            yield text;
          }
        }
        final rest = filter.flush();
        if (rest.isNotEmpty) yield rest;
        return;
      } catch (_) {
        if (produced || _cancelled) rethrow;
        // Biçim kuralı kabul edilmedi: kuralsız üret.
      }
    }
    final filter = _ThinkFilter(onThinking);
    await for (final chunk in plain(null)) {
      final text = filter.add(chunk.text);
      if (text.isNotEmpty) yield text;
    }
    final rest = filter.flush();
    if (rest.isNotEmpty) yield rest;
  }

  @override
  void cancel() {
    _cancelled = true;
    try {
      _engine?.cancelGeneration();
    } catch (_) {}
  }

  @override
  Future<void> release() async {
    final e = _engine;
    _engine = null;
    if (e == null) return;
    debugPrint('[bellek] dil modeli bellekten birakildi');
    cancel();
    try {
      await e.dispose();
    } catch (_) {}
  }
}

/// EmbeddingGemma ile anlam araması: "Bitkiler besinini nasıl üretir?"
/// sorusu "fotosentez" geçen paragrafı da bulur. Vektörler 256 boyuta
/// kısaltılır (Matryoshka), indeks küçük ve hızlı kalır.
class LlamaEmbedder implements Embedder {
  LlamaEmbedder({required this.modelPath, this.dims = 256, this.threads = 2, this.guard});

  final String modelPath;
  final int dims;
  final int threads;

  /// Bellek yetmezliğinden kapanmayı izler (bkz. [LoadGuard]).
  final LoadGuard? guard;

  /// [LoadGuard] içindeki adı.
  static const guardName = 'anlam';

  /// Belge metni bu uzunlukta kesilir (modelin bağlam penceresine sığsın).
  /// Türkçede (özellikle eski metinlerdeki ġ, ŋ, ė gibi harflerle) 1 karakter
  /// ~0,8 token olabilir; 1024 tokenlık pencereye sığması için 1200 karakter.
  static const int maxChars = 1200;

  llama.LlamaEngine? _engine;
  Future<llama.LlamaEngine>? _loading;

  @override
  String get id => 'embeddinggemma-$dims';

  @override
  int get dim => dims;

  @override
  double get strongMatchThreshold => 0.42;

  Future<llama.LlamaEngine> _ensure() {
    final e = _engine;
    if (e != null) return Future.value(e);
    return _loading ??= _load();
  }

  Future<llama.LlamaEngine> _load() async {
    try {
      final g = guard;
      return g == null ? await _open() : await g.run(guardName, _open);
    } finally {
      _loading = null;
    }
  }

  Future<llama.LlamaEngine> _open() async {
    final engine = llama.LlamaEngine(llama.LlamaBackend());
    try {
      await engine.setModel(
        llama.LlamaModel(llama.ModelSource.path(modelPath)),
        params: llama.ModelParams(
          contextSize: 1024,
          batchSize: 1024,
          microBatchSize: 1024,
          device: llama.ComputeDevice.cpu,
          numberOfThreads: threads,
          numberOfThreadsBatch: threads,
        ),
      );
      _engine = engine;
      return engine;
    } catch (_) {
      await engine.dispose();
      rethrow;
    }
  }

  Future<void> warmUp() => _ensure();

  @override
  Future<Float32List> embedDocument({required String title, required String text}) {
    final t = title.trim().isEmpty ? 'none' : title.trim();
    final body = text.length > maxChars ? text.substring(0, maxChars) : text;
    return _embed('title: $t | text: $body');
  }

  @override
  Future<Float32List> embedQuery(String query) => _embed('task: search result | query: $query');

  Future<Float32List> _embed(String input) async {
    final engine = await _ensure();
    var text = input;
    for (var attempt = 0;; attempt++) {
      try {
        return _normalize(await engine.embed(text, normalize: true));
      } catch (e) {
        // Metin yine de pencereye sığmadıysa kısaltıp yeniden dene.
        final tooLong = '$e'.contains('tokens');
        if (!tooLong || attempt >= 3 || text.length < 200) rethrow;
        text = text.substring(0, (text.length * 0.6).floor());
      }
    }
  }

  Float32List _normalize(List<double> v) {
    final n = math.min(dims, v.length);
    final out = Float32List(n);
    var norm = 0.0;
    for (var i = 0; i < n; i++) {
      out[i] = v[i];
      norm += v[i] * v[i];
    }
    norm = math.sqrt(norm);
    if (norm > 0) {
      for (var i = 0; i < n; i++) {
        out[i] = out[i] / norm;
      }
    }
    return out;
  }

  Future<void> release() async {
    final e = _engine;
    _engine = null;
    if (e == null) return;
    try {
      await e.dispose();
    } catch (_) {}
  }
}

/// Sohbet şablonu düşünme bölümünü ayıramazsa `<think>…</think>` metni
/// cevaba karışabilir; bu süzgeç onu ayıklar (parçalar token token gelir).
class _ThinkFilter {
  _ThinkFilter(this.onThinking);
  final void Function(String thought)? onThinking;
  bool _inside = false;
  String _pending = '';

  String add(String piece) {
    if (piece.isEmpty) return '';
    var s = _pending + piece;
    _pending = '';
    final out = StringBuffer();
    while (s.isNotEmpty) {
      final tag = _inside ? '</think>' : '<think>';
      final i = s.indexOf(tag);
      if (i < 0) {
        // Etiketin yarısı bu parçanın sonunda olabilir: bir sonrakine sakla.
        var keep = 0;
        for (var k = tag.length - 1; k > 0; k--) {
          if (s.endsWith(tag.substring(0, k))) {
            keep = k;
            break;
          }
        }
        final body = s.substring(0, s.length - keep);
        _pending = s.substring(s.length - keep);
        if (_inside) {
          if (body.isNotEmpty) onThinking?.call(body);
        } else {
          out.write(body);
        }
        break;
      }
      final body = s.substring(0, i);
      if (_inside) {
        if (body.isNotEmpty) onThinking?.call(body);
      } else {
        out.write(body);
      }
      _inside = !_inside;
      s = s.substring(i + tag.length);
    }
    return out.toString();
  }

  /// Üretim bitince bekleyen (etiket olmadığı anlaşılan) metin.
  String flush() {
    final rest = _inside ? '' : _pending;
    _pending = '';
    return rest;
  }
}
