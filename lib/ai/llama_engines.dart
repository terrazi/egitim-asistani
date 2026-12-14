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

  /// Model açılmadan önce bellek sınırdaysa çağrılır: program öteki modelleri (ör. anlam modeli) bırakıp yer açar.
  Future<void> Function()? makeRoom;

  /// Android: bu kadar pay (model dosyasının üstüne) varsa model rahat açılır (bağlam 2048, olağan parti).
  static const androidHeadroomMb = 400;

  /// Bu paydan azsa bağlam 2048'e iner.
  static const fullContextHeadroomMb = 1500;

  /// Dar bellekte hesaplama arabelleğini küçültmek için istem 256'şar token işlenir (olağan: 512).
  static const smallBatch = 256;

  /// Önceki açılışta dil modeli yüklenirken ya da ilk cevabı üretirken program kapandıysa dar bellekte açılmaz (yalnız rahat
  /// payla açılır).
  bool cautious = false;

  /// Boş belleğe göre ayar; null: model açılmamalı.
  ///
  /// Android (Samsung günlüğü, 12.12.2026, Qwen3.5 4B = 2463 MB): 2292 MB boşken açılan model yarım dakika sonra "BELLEK
  /// YETMEDİ" ile kapandı; 2622 MB boşken çalıştı. Kural: model + 1500 MB → tam bağlam; model + 400 MB → bağlam 2048; en az
  /// model kadar → bağlam 2048 ve küçük parti ([smallBatch]; [cautious] ise bu basamak yok); daha az → açılmaz.
  /// iPhone (os_proc_available_memory: programın kapatılmadan kullanabileceği bellek; okunan model dosyası buna sayılmaz):
  /// modelin yarısından azsa açılmaz, model + 1500 MB'tan azsa bağlam 2048.
  static ({int context, bool small})? fitFor(
      {required int freeMb, required int modelMb, required int contextSize, required bool android, bool cautious = false}) {
    final short = contextSize > 2048 ? 2048 : contextSize;
    if (modelMb <= 0) return (context: contextSize, small: false);
    if (!android) {
      if (freeMb < modelMb ~/ 2) return null;
      return (context: freeMb < modelMb + fullContextHeadroomMb ? short : contextSize, small: false);
    }
    if (freeMb >= modelMb + fullContextHeadroomMb) return (context: contextSize, small: false);
    if (freeMb >= modelMb + androidHeadroomMb) return (context: short, small: false);
    if (!cautious && freeMb >= modelMb) return (context: short, small: true);
    return null;
  }

  /// [fitFor] açılmaz derse gereken en az boş bellek.
  static int neededMb({required int modelMb, required bool android, bool cautious = false}) =>
      android ? modelMb + (cautious ? androidHeadroomMb : 0) : modelMb ~/ 2;

  static Future<int?> _freeMb() async {
    try {
      final st = await SystemChannel.deviceStatus().timeout(const Duration(seconds: 2));
      final v = st['availRamMb'];
      if (v is num && v > 0) return v.toInt();
    } catch (_) {}
    return null;
  }

  /// Telefon: model açılmadan önce boş belleğe bakılır (Android: sistemin boş belleği; iPhone: programın kapatılmadan
  /// kullanabileceği bellek). Sınırdaysa önce öteki modeller bırakılıp yeniden ölçülür ([makeRoom]); yine sınırdaysa bağlam
  /// 2048'e iner (gerekirse küçük partiyle); yetmiyorsa model hiç açılmaz ve neden söylenir — yoksa telefon programı cevabın
  /// ortasında kapatıyordu (Android: "BELLEK YETMEDİ"; iPhone: sistemin bellek sınırı).
  Future<({int context, bool small})> _fit() async {
    if (!Platform.isAndroid && !Platform.isIOS) return (context: contextSize, small: false);
    var free = await _freeMb();
    if (free == null) return (context: contextSize, small: false);
    var modelMb = 0;
    try {
      modelMb = File(modelPath).lengthSync() ~/ (1024 * 1024);
    } catch (_) {}
    final android = Platform.isAndroid;
    debugPrint('[bellek] bos bellek $free MB, dil modeli $modelMb MB${cautious ? ' (onceki kapanma: temkinli)' : ''}');
    ({int context, bool small})? fit(int f) =>
        fitFor(freeMb: f, modelMb: modelMb, contextSize: contextSize, android: android, cautious: cautious);
    var got = fit(free);
    final room = makeRoom;
    if (room != null && (got == null || got.context < contextSize || got.small)) {
      try {
        await room();
        await Future<void>.delayed(const Duration(milliseconds: 300));
      } catch (_) {}
      final again = await _freeMb();
      if (again != null && again > free) {
        debugPrint('[bellek] yer acildi: bos bellek $again MB');
        free = again;
        got = fit(free);
      }
    }
    if (got == null) {
      final need = neededMb(modelMb: modelMb, android: android, cautious: cautious);
      debugPrint('[bellek] dil modeli acilmadi: bos bellek $free MB, gereken $need MB');
      throw EngineError('Telefonun boş belleği $displayName için yetmiyor ($free MB boş, en az $need MB gerekli). '
          'Son uygulamalardan öteki uygulamaları kapatıp yeniden deneyin; sık oluyorsa model paketini "dengeli" (2B) '
          'seçenekle hazırlayın.');
    }
    if (got.context < contextSize || got.small) {
      debugPrint('[bellek] bellek sinirda: baglam ${got.context}${got.small ? ', kucuk parti ($smallBatch)' : ''}');
    }
    return got;
  }

  Future<llama.LlamaEngine> _openOn(llama.ComputeDevice device) async {
    final began = DateTime.now();
    final fit = await _fit(); // bellek yetmiyorsa motor hiç kurulmadan durur
    final ctx = fit.context;
    final engine = llama.LlamaEngine(llama.LlamaBackend());
    debugPrint('[bellek] dil modeli yukleniyor: $displayName ($device, $threads is parcacigi, baglam $ctx'
        '${fit.small ? ', parti $smallBatch' : ''})');
    try {
      await engine.setModel(
        llama.LlamaModel(llama.ModelSource.path(modelPath)),
        params: fit.small
            ? llama.ModelParams(
                contextSize: ctx,
                device: device,
                numberOfThreads: threads,
                numberOfThreadsBatch: threads,
                batchSize: smallBatch,
                microBatchSize: smallBatch,
              )
            : llama.ModelParams(
                contextSize: ctx,
                device: device,
                numberOfThreads: threads,
                numberOfThreadsBatch: threads,
              ),
      );
      _engine = engine;
      _context = ctx;
      _proven = false;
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

  /// Açıldıktan sonra en az bir cevabı kapanmadan üretti mi.
  bool _proven = false;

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
    // Model açıldıktan sonraki ilk cevap da kapanma işaretiyle izlenir: Android programı modelin yüklenmesinden çok ilk cevabı
    // üretirken bellek yetmeyince kapatıyor (Samsung günlüğü). Kapanırsa bir sonraki açılışta sayılır, model temkinli açılır.
    final g = _proven ? null : guard;
    g?.begin(guardName);
    var ok = false;
    try {
      yield* _chat(turns,
          maxTokens: maxTokens, temperature: temperature, thinkBudget: thinkBudget, onThinking: onThinking, grammar: grammar);
      ok = true;
    } finally {
      _active--;
      if (g != null) {
        g.end(guardName, ok: ok);
        if (ok) _proven = true;
      }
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
    final room = context - promptTokens - 32; // açık modelin bağlamı (bellek sınırdaysa 2048)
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
  int _active = 0;

  /// Yüklemeden önce sorulur; false ise yüklenmez (küçük bellekli telefonda dil modeli bellekteyken anlam modeli yanına
  /// yüklenince iPhone programı kapatabiliyor). Arama bu durumda kelime eşleşmesiyle yapılır.
  Future<bool> Function()? mayLoad;

  /// Model bellekte mi.
  bool get loaded => _engine != null;

  /// Yükleniyor ya da vektör hesaplıyor (bu sırada bellekten bırakılmaz).
  bool get busy => _active > 0 || _loading != null;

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
      final may = mayLoad;
      if (may != null && !await may()) {
        throw const EmbedderDeferred();
      }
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
    _active++;
    try {
      return await _embedText(input);
    } finally {
      _active--;
    }
  }

  Future<Float32List> _embedText(String input) async {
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
