/// İnternetteki yapay zeka firmaları ve modelleri (Gemini, Claude, ChatGPT, Modal).
///
/// Kullanıcı Ayarlar'da her firmanın en çok 6 modelini girer; her firmadan en
/// çok 3'ü Sınav için, en çok 3'ü Eğitim için işaretlenir.
///  - Sınav: işaretli modellere soru AYNI ANDA gider ([raceModels]); ilk gelen
///    cevap gösterilir/okunur, üstünlük sırası daha yüksek model cevap verince
///    (ayara göre) cevap onunla değişir.
///  - Eğitim: işaretli modeller üstünlük sırasıyla denenir ([firstAnswer]).
/// Yalnız dart:io kullanır (yeni paket yok); ağ katmanı testte taklit edilir.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

enum AiFirm { gemini, claude, openai, modal }

extension AiFirmInfo on AiFirm {
  String get label => switch (this) {
        AiFirm.gemini => 'Gemini (Google)',
        AiFirm.claude => 'Claude (Anthropic)',
        AiFirm.openai => 'ChatGPT (OpenAI)',
        AiFirm.modal => 'Modal (kendi sunucun)',
      };

  /// Anahtar alanının adı (Modal'da anahtar yerine sunucu adresi girilir).
  String get keyLabel => this == AiFirm.modal ? 'Sunucu adresi' : 'API anahtarı';

  String get keyHint => switch (this) {
        AiFirm.gemini => 'AIza…',
        AiFirm.claude => 'sk-ant-…',
        AiFirm.openai => 'sk-…',
        AiFirm.modal => 'https://…modal.run',
      };
}

/// Modelin kullanılacağı bölüm.
enum AiScope { sinav, egitim }

/// Bir firmanın bir model yuvası.
class AiModel {
  const AiModel({
    required this.firm,
    this.id = '',
    this.name = '',
    this.sinav = false,
    this.egitim = false,
    this.rank = 5,
  });

  final AiFirm firm;

  /// Model kimliği (ör. gemini-3.8-flash, claude-sonnet-5-5, gpt-5.1, qwen-vision).
  final String id;

  /// Ekranda görünen ad (boşsa kimlik).
  final String name;

  /// Sınav bölümünde bu modele sorulsun.
  final bool sinav;

  /// Eğitim bölümünde bu modele sorulsun.
  final bool egitim;

  /// Üstünlük sırası: 1 en üst. Küçük sayı = daha çok itibar edilir.
  final int rank;

  String get label => name.trim().isNotEmpty ? name.trim() : id.trim();
  bool get filled => id.trim().isNotEmpty;
  bool used(AiScope scope) => scope == AiScope.sinav ? sinav : egitim;

  AiModel copyWith({String? id, String? name, bool? sinav, bool? egitim, int? rank}) => AiModel(
        firm: firm,
        id: id ?? this.id,
        name: name ?? this.name,
        sinav: sinav ?? this.sinav,
        egitim: egitim ?? this.egitim,
        rank: rank ?? this.rank,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'sinav': sinav, 'egitim': egitim, 'rank': rank};

  static AiModel fromJson(AiFirm firm, Map<String, dynamic> j) => AiModel(
        firm: firm,
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        sinav: j['sinav'] == true,
        egitim: j['egitim'] == true,
        rank: _rank(j['rank']),
      );

  static int _rank(Object? v) {
    final n = v is num ? v.toInt() : int.tryParse('$v') ?? 5;
    return n < 1 ? 1 : (n > 99 ? 99 : n);
  }
}

/// Firmalar, anahtarlar, model yuvaları ve yarış davranışı.
class EngineConfig {
  EngineConfig({
    Map<AiFirm, String>? keys,
    Map<AiFirm, List<AiModel>>? models,
    this.raceCount = 2,
    this.raceOverride = true,
    this.raceReread = true,
    this.raceWaitSeconds = 30,
  })  : keys = {for (final f in AiFirm.values) f: (keys?[f] ?? '').trim()},
        models = {for (final f in AiFirm.values) f: _six(f, models?[f])};

  /// Firma başına girilebilen model sayısı.
  static const slots = 6;

  /// Firma başına aynı anda soru gönderilebilen model sayısı.
  static const maxActive = 3;

  /// Firma anahtarı (Modal'da sunucu adresi).
  final Map<AiFirm, String> keys;
  final Map<AiFirm, List<AiModel>> models;

  /// Sınav: kaç modelin cevabı değerlendirilsin (1 = yalnız ilk gelen).
  final int raceCount;

  /// Sınav: üstünlük sırası daha yüksek model cevap verince cevap değişsin.
  final bool raceOverride;

  /// Sınav: cevap değişince yeniden sesli okunsun.
  final bool raceReread;

  /// Sınav: ilk cevaptan sonra üst modeller için en çok beklenen süre (sn).
  final int raceWaitSeconds;

  static List<AiModel> _six(AiFirm f, List<AiModel>? given) => [
        for (var i = 0; i < slots; i++) (given != null && i < given.length) ? given[i] : AiModel(firm: f),
      ];

  /// İlk kurulum: bilinen model kimlikleri hazır gelir, hiçbiri işaretli değildir
  /// (kullanıcı anahtarını girip işaretleyene kadar uygulama eskisi gibi çalışır).
  factory EngineConfig.defaults() => EngineConfig(models: {
        AiFirm.gemini: const [
          AiModel(firm: AiFirm.gemini, id: 'gemini-4-neon', name: 'Gemini 4 Neon', rank: 2),
          AiModel(firm: AiFirm.gemini, id: 'gemini-4-hydrogen', name: 'Gemini 4 Hydrogen', rank: 3),
          AiModel(firm: AiFirm.gemini, id: 'gemini-3.8-flash', name: 'Gemini 3.8 Flash', rank: 4),
          AiModel(firm: AiFirm.gemini, id: 'gemini-3.5-flash-lite', name: 'Gemini 3.5 Flash-Lite', rank: 6),
        ],
        AiFirm.claude: const [
          AiModel(firm: AiFirm.claude, id: 'claude-sonnet-5-5', name: 'Claude Sonnet 5.5', rank: 1),
          AiModel(firm: AiFirm.claude, id: 'claude-opus-5-5', name: 'Claude Opus 5.5', rank: 1),
          AiModel(firm: AiFirm.claude, id: 'claude-haiku-5-5', name: 'Claude Haiku 5.5', rank: 5),
        ],
        AiFirm.openai: const [
          AiModel(firm: AiFirm.openai, id: 'gpt-5.1', name: 'GPT-5.1', rank: 2),
          AiModel(firm: AiFirm.openai, id: 'gpt-5.2', name: 'GPT-5.2', rank: 2),
        ],
        AiFirm.modal: const [
          AiModel(firm: AiFirm.modal, id: 'qwen-vision', name: 'Qwen3-VL (Modal)', rank: 9),
        ],
      });

  /// [scope] için soru gönderilecek modeller: anahtarı girilmiş firmaların,
  /// kimliği dolu ve işaretli ilk [maxActive] modeli; üstünlük sırasına göre.
  List<AiModel> active(AiScope scope) {
    final out = <AiModel>[];
    for (final f in AiFirm.values) {
      if (keys[f]!.isEmpty) continue;
      out.addAll(models[f]!.where((m) => m.filled && m.used(scope)).take(maxActive));
    }
    final indexed = [for (var i = 0; i < out.length; i++) (i, out[i])];
    indexed.sort((a, b) => a.$2.rank != b.$2.rank ? a.$2.rank.compareTo(b.$2.rank) : a.$1.compareTo(b.$1));
    return [for (final e in indexed) e.$2];
  }

  /// [firm] firmasında [scope] için işaretli model sayısı.
  int activeCount(AiFirm firm, AiScope scope) => models[firm]!.where((m) => m.filled && m.used(scope)).length;

  /// Yuvayı değiştirir. Firma başına [maxActive] sınırını aşan işaretleme
  /// reddedilir (null döner).
  EngineConfig? withModel(AiFirm firm, int slot, AiModel next) {
    final list = [...models[firm]!];
    list[slot] = next;
    for (final scope in AiScope.values) {
      if (list.where((m) => m.filled && m.used(scope)).length > maxActive) return null;
    }
    return _copy(models: {...models, firm: list});
  }

  EngineConfig withKey(AiFirm firm, String key) => _copy(keys: {...keys, firm: key.trim()});

  EngineConfig withRace({int? count, bool? override, bool? reread, int? waitSeconds}) => EngineConfig(
        keys: keys,
        models: models,
        raceCount: (count ?? raceCount).clamp(1, 12).toInt(),
        raceOverride: override ?? raceOverride,
        raceReread: reread ?? raceReread,
        raceWaitSeconds: (waitSeconds ?? raceWaitSeconds).clamp(0, 600).toInt(),
      );

  EngineConfig _copy({Map<AiFirm, String>? keys, Map<AiFirm, List<AiModel>>? models}) => EngineConfig(
        keys: keys ?? this.keys,
        models: models ?? this.models,
        raceCount: raceCount,
        raceOverride: raceOverride,
        raceReread: raceReread,
        raceWaitSeconds: raceWaitSeconds,
      );

  Map<String, dynamic> toJson() => {
        'keys': {for (final f in AiFirm.values) f.name: keys[f]},
        'models': {
          for (final f in AiFirm.values) f.name: [for (final m in models[f]!) m.toJson()],
        },
        'raceCount': raceCount,
        'raceOverride': raceOverride,
        'raceReread': raceReread,
        'raceWaitSeconds': raceWaitSeconds,
      };

  /// Kayıtlı ayarı okur; bozuksa ya da yoksa varsayılan döner.
  static EngineConfig decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return EngineConfig.defaults();
    try {
      final j = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final keys = (j['keys'] as Map?)?.cast<String, dynamic>() ?? const {};
      final models = (j['models'] as Map?)?.cast<String, dynamic>() ?? const {};
      final count = j['raceCount'];
      final wait = j['raceWaitSeconds'];
      return EngineConfig(
        keys: {for (final f in AiFirm.values) f: (keys[f.name] ?? '').toString()},
        models: {
          for (final f in AiFirm.values)
            f: [
              for (final m in (models[f.name] as List?) ?? const [])
                AiModel.fromJson(f, (m as Map).cast<String, dynamic>()),
            ],
        },
        raceCount: (count is num ? count.toInt() : 2).clamp(1, 12).toInt(),
        raceOverride: j['raceOverride'] != false,
        raceReread: j['raceReread'] != false,
        raceWaitSeconds: (wait is num ? wait.toInt() : 30).clamp(0, 600).toInt(),
      );
    } catch (_) {
      return EngineConfig.defaults();
    }
  }

  String encode() => jsonEncode(toJson());
}

/// Firma isteği başarısız oldu (ağ, anahtar, kota, boş cevap…).
class EngineError implements Exception {
  const EngineError(this.message, {this.status = 0, this.timedOut = false});
  final String message;
  final int status;

  /// Model süresinde cevap vermedi.
  final bool timedOut;
  @override
  String toString() => message;
}

typedef HttpReply = ({int status, String body});

/// Ağ katmanı: JSON gövdeli POST. Testlerde taklidi verilir.
typedef HttpPost = Future<HttpReply> Function(Uri uri, Map<String, String> headers, String body, Duration timeout);

Future<HttpReply> _ioPost(Uri uri, Map<String, String> headers, String body, Duration timeout) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    final req = await client.postUrl(uri);
    headers.forEach(req.headers.set);
    req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
    final bytes = utf8.encode(body);
    req.contentLength = bytes.length; // parçalı (chunked) gönderim yerine net uzunluk
    req.add(bytes);
    final resp = await req.close().timeout(timeout);
    final text = await resp.transform(utf8.decoder).join().timeout(timeout);
    return (status: resp.statusCode, body: text);
  } on SocketException catch (e) {
    throw EngineError('İnternete ulaşılamadı: ${e.message}');
  } on HandshakeException catch (e) {
    throw EngineError('Güvenli bağlantı kurulamadı: ${e.message}');
  } on TimeoutException {
    throw const EngineError('Süresinde cevap gelmedi.');
  } finally {
    client.close(force: true);
  }
}

/// Model cevabından akıl yürütmeyi ayıklar: `<think>…</think>` ve
/// "=== CEVAPLAR ===" işaretinden öncesi atılır.
String stripReasoning(String text) {
  var t = text;
  final think = t.lastIndexOf('</think>');
  if (think >= 0) t = t.substring(think + '</think>'.length);
  const mark = '=== CEVAPLAR ===';
  final at = t.lastIndexOf(mark);
  if (at >= 0) t = t.substring(at + mark.length);
  return t.trim();
}

/// Sınav isteğinin ek ayarları (Windows'taki "Bekleme süresi", "Düşünme düzeyi", "Yüksek çözünürlük").
class AskOptions {
  const AskOptions({
    this.thinking = 'auto',
    this.highResolution = false,
    this.timeout,
    this.sourceStores = const [],
    this.sourceInstruction = '',
    this.onNote,
    this.audio,
    this.video,
    this.largeUpload = false,
    this.uploader,
    this.uploads,
  });

  /// Sesle okunan sorunun ses kaydı (WAV). Yalnız Gemini'ye gider; diğer firmalar yok sayar.
  final Uint8List? audio;

  /// Kamerayla çekilen sorunun kısa videosu (MP4, saniyede iki kare; eski "Video Gemini'ye de gönderilir"). Yalnız Gemini'ye gider.
  final Uint8List? video;

  /// Gemini'de görüntüler 3 MB'tan büyükse PDF olarak bir kez yüklenip adresiyle gider (eski "Büyük PDF'i dosya olarak yükle").
  final bool largeUpload;

  /// Görüntülerden PDF yapıp Gemini'ye yükler; dönüş: dosya adresi (yüklenemezse null: görüntüler isteğin içinde gider).
  final Future<String?> Function(List<Uint8List> images, String key)? uploader;

  /// Bu isteğin yüklemeleri (anahtar başına bir kez; aynı anda sorulan modeller aynı dosyayı kullanır).
  final Map<String, Future<String?>>? uploads;

  AskOptions _with({
    String? thinking,
    Duration? timeout,
    void Function(String note)? onNote,
    Uint8List? audio,
    bool keepAudio = true,
    Uint8List? video,
    bool keepVideo = true,
    Map<String, Future<String?>>? uploads,
  }) =>
      AskOptions(
        thinking: thinking ?? this.thinking,
        highResolution: highResolution,
        timeout: timeout ?? this.timeout,
        sourceStores: sourceStores,
        sourceInstruction: sourceInstruction,
        onNote: onNote ?? this.onNote,
        audio: keepAudio ? this.audio : audio,
        video: keepVideo ? this.video : video,
        largeUpload: largeUpload,
        uploader: uploader,
        uploads: uploads ?? this.uploads,
      );

  AskOptions withAudio(Uint8List? wav) => _with(audio: wav, keepAudio: false);

  AskOptions withVideo(Uint8List? clip) => _with(video: clip, keepVideo: false);

  /// Yeni istek: yüklemeler bu istek için yeniden yapılır.
  AskOptions freshUploads() => _with(uploads: <String, Future<String?>>{});

  AskOptions copyWith({String? thinking, Duration? timeout, void Function(String note)? onNote}) =>
      _with(thinking: thinking, timeout: timeout, onNote: onNote);

  /// Gemini dosya arama depoları (kaynaklara göre cevaplama); boşsa kaynaksız sorulur.
  final List<String> sourceStores;

  /// Kaynaklar açıkken sistem talimatına eklenen metin.
  final String sourceInstruction;

  /// İstekle ilgili not (cevabın dayandığı kaynaklar, deponun reddedilmesi).
  final void Function(String note)? onNote;

  /// 'high': Gemini 3 ve sonrasından en yüksek düşünme düzeyi istenir; 'auto': modelin kendi varsayılanı.
  final String thinking;

  /// Gemini görüntüyü yüksek çözünürlükte okusun.
  final bool highResolution;

  /// Bir modelin cevabı için beklenen süre; null: istemcinin varsayılanı.
  final Duration? timeout;
}

/// Gemini'de görüntüler bundan büyükse (bayt) "Büyük dosyayı yükle" açıkken PDF olarak yüklenir (Windows: GEMINI_UPLOAD_THRESHOLD).
const int geminiUploadThreshold = 3000000;

/// Soru videosunun Gemini'ye bildirilen kare hızı (Windows: VIDEO_FPS).
const double geminiVideoFps = 2.0;

/// Cevabın dayandığı kaynak parçalarının özeti (Windows: source_use + source_use_text ile aynı metin).
String sourceUseText(Map<String, dynamic> reply) {
  final candidates = (reply['candidates'] as List?) ?? const [];
  final counts = <String, int>{};
  if (candidates.isNotEmpty && candidates.first is Map) {
    final first = candidates.first as Map;
    final meta = (first['groundingMetadata'] ?? first['grounding_metadata']) as Map? ?? const {};
    for (final chunk in ((meta['groundingChunks'] ?? meta['grounding_chunks']) as List?) ?? const []) {
      if (chunk is! Map) continue;
      final ctx = (chunk['retrievedContext'] ?? chunk['retrieved_context']) as Map? ?? const {};
      final raw = (ctx['title'] ?? '').toString().trim();
      final title = raw.isEmpty ? 'adsız belge' : raw;
      counts[title] = (counts[title] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return 'bu cevapta kaynaklardan parça gelmedi (Gemini kendi bilgisiyle cevapladı)';
  final use = counts.entries.toList()
    ..sort((a, b) => a.value != b.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final total = use.fold<int>(0, (sum, e) => sum + e.value);
  return 'cevap $total kaynak parçasına dayandı: ${use.map((e) => '${e.key} ×${e.value}').join(', ')}';
}

/// İsteğe konacak Gemini düşünme düzeyi ya da null (Windows: sk/gemini.py thinking_level ile aynı kural).
String? geminiThinkingLevel(String model, String setting) {
  final name = model.toLowerCase().replaceAll('models/', '').trim();
  if (setting != 'high') return name.startsWith('gemma') ? 'high' : null;
  return name.startsWith('gemini-2') ? null : 'high';
}

/// ChatGPT ve Modal'a bir istekte giden en çok görüntü sayısı.
const int maxOpenAiImages = 6;

/// Firmaların API'leriyle konuşan istemci.
class CloudEngines {
  CloudEngines({HttpPost? post, this.timeout = const Duration(seconds: 150)}) : _post = post ?? _ioPost;

  final HttpPost _post;
  final Duration timeout;

  /// Tek bir modele sorar; temiz cevap metnini döndürür. Hata: [EngineError].
  /// [jpeg] verilirse (kamera karesi) görebilen modellere görüntü olarak gider.
  Future<String> ask(
    AiModel model,
    String key, {
    required String system,
    required String text,
    Uint8List? jpeg,
    List<Uint8List>? jpegs,
    AskOptions? options,
  }) async {
    // Sınav taramasında birden çok kare aynı istekte gider (zaman sırasıyla).
    final images = <Uint8List>[...?jpegs, ?jpeg];
    if (key.trim().isEmpty) throw EngineError('${model.firm.label}: ${model.firm.keyLabel.toLowerCase()} girilmemiş.');
    final raw = switch (model.firm) {
      AiFirm.gemini => await _gemini(model, key.trim(), system, text, images, options),
      AiFirm.claude => await _claude(model, key.trim(), system, text, images, options?.timeout),
      AiFirm.openai => await _openAiStyle(
          Uri.parse('https://api.openai.com/v1/chat/completions'), model, key.trim(), system, text, images,
          firm: 'ChatGPT', limit: options?.timeout),
      AiFirm.modal => await _modal(model, key.trim(), system, text, images, options?.timeout),
    };
    final clean = stripReasoning(raw);
    if (clean.isEmpty) throw EngineError('${model.label} boş cevap verdi.');
    return clean;
  }

  // ------------------------------------------------------------------ Gemini
  /// Düşünme ayarını geri çeviren modeller: bu çalıştırmada ayar onlara gönderilmez.
  final Set<String> _noThinking = {};

  Future<String> _gemini(AiModel m, String key, String system, String text, List<Uint8List> images,
      [AskOptions? options]) async {
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/${m.id.trim()}:generateContent');
    final name = m.id.trim();
    final level = options == null || _noThinking.contains(name) ? null : geminiThinkingLevel(name, options.thinking);
    final stores = options?.sourceStores ?? const <String>[];
    // Büyük görüntüler: PDF olarak bir kez yüklenir, adresiyle gider; yüklenemezse görüntüler isteğin içinde gider
    String? fileUri;
    final total = images.fold<int>(0, (a, b) => a + b.length);
    if (options != null && options.largeUpload && options.uploader != null && images.isNotEmpty && total > geminiUploadThreshold) {
      final cache = options.uploads ?? <String, Future<String?>>{};
      fileUri = await cache.putIfAbsent(key, () => options.uploader!(images, key).catchError((Object _) => null));
    }
    final video = options?.video;
    var videoFps = true;
    Map<String, dynamic> build({required bool thinking, required bool sources}) {
      final config = <String, dynamic>{
        if (options != null && options.highResolution && images.isNotEmpty) 'mediaResolution': 'MEDIA_RESOLUTION_HIGH',
        if (thinking && level != null) 'thinkingConfig': {'thinkingLevel': level},
      };
      final systemParts = [
        if (system.isNotEmpty) {'text': system},
        if (sources && (options?.sourceInstruction ?? '').isNotEmpty) {'text': options!.sourceInstruction},
      ];
      return <String, dynamic>{
        if (config.isNotEmpty) 'generationConfig': config,
        if (systemParts.isNotEmpty) 'systemInstruction': {'parts': systemParts},
        // Kaynaklara göre cevaplama: dosya arama aracı (kullanıcının yüklediği kitaplar, notlar).
        if (sources)
          'tools': [
            {
              'file_search': {'file_search_store_names': stores},
            },
          ],
        'contents': [
          {
            'role': 'user',
            'parts': [
              if (fileUri != null)
                {
                  'fileData': {'mimeType': 'application/pdf', 'fileUri': fileUri},
                }
              else
                for (final jpeg in images)
                  {
                    'inlineData': {'mimeType': 'image/jpeg', 'data': base64Encode(jpeg)},
                  },
              if (video != null)
                {
                  'inlineData': {'mimeType': 'video/mp4', 'data': base64Encode(video)},
                  if (videoFps) 'videoMetadata': {'fps': geminiVideoFps},
                },
              if (options?.audio != null)
                {
                  'inlineData': {'mimeType': 'audio/wav', 'data': base64Encode(options!.audio!)},
                },
              {'text': text},
            ],
          },
        ],
      };
    }

    var thinking = level != null;
    var sources = stores.isNotEmpty;
    Map<String, dynamic> j;
    while (true) {
      try {
        j = await _json(uri, {'x-goog-api-key': key}, build(thinking: thinking, sources: sources), 'Gemini', options?.timeout);
        break;
      } on EngineError catch (e) {
        // Model düşünme ayarını kabul etmediyse ayarsız yeniden denenir.
        if (thinking && e.status == 400 && e.message.toLowerCase().contains('thinking')) {
          _noThinking.add(name);
          thinking = false;
          continue;
        }
        // Eski programdaki gibi: kare hızı bildirilen video isteği reddedildiyse kare hızı bildirilmeden yeniden denenir
        if (video != null && videoFps && e.status == 400) {
          videoFps = false;
          continue;
        }
        // Kaynak depolu istek reddedildiyse aynı istek kaynaksız denenir (reddin nedeni depo olabilir).
        if (sources && (e.status == 400 || e.status == 403 || e.status == 404)) {
          sources = false;
          options?.onNote?.call('Gemini kaynak deposunu kabul etmedi; cevap kaynaksız verildi.');
          continue;
        }
        rethrow;
      }
    }
    if (sources) options?.onNote?.call('Kaynaklar: ${sourceUseText(j)}');
    final candidates = (j['candidates'] as List?) ?? const [];
    if (candidates.isEmpty) return '';
    final parts = (((candidates.first as Map)['content'] as Map?)?['parts'] as List?) ?? const [];
    return [
      for (final p in parts)
        if (p is Map && p['thought'] != true) (p['text'] ?? '').toString(),
    ].join();
  }

  // ------------------------------------------------------------------ Claude
  Future<String> _claude(AiModel m, String key, String system, String text, List<Uint8List> images,
      [Duration? limit]) async {
    final body = {
      'model': m.id.trim(),
      'max_tokens': 8000,
      if (system.isNotEmpty) 'system': system,
      'messages': [
        {
          'role': 'user',
          'content': [
            for (final jpeg in images)
              {
                'type': 'image',
                'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': base64Encode(jpeg)},
              },
            {'type': 'text', 'text': text},
          ],
        },
      ],
    };
    final j = await _json(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      {'x-api-key': key, 'anthropic-version': '2023-06-01'},
      body,
      'Claude',
      limit,
    );
    final content = (j['content'] as List?) ?? const [];
    return [
      for (final p in content)
        if (p is Map && p['type'] == 'text') (p['text'] ?? '').toString(),
    ].join();
  }

  // ------------------------------------------------- OpenAI biçimi (ChatGPT, Modal /v1)
  Future<String> _openAiStyle(
    Uri uri,
    AiModel m,
    String key,
    String system,
    String text,
    List<Uint8List> allImages, {
    required String firm,
    bool ownServer = false,
    Duration? limit,
  }) async {
    // Çok sayıda benzer kare modeli şaşırtıyor: en çok [maxOpenAiImages] görüntü gider (Windows ile aynı sınır).
    final images = allImages.length > maxOpenAiImages ? allImages.sublist(0, maxOpenAiImages) : allImages;
    final messages = [
      if (system.isNotEmpty) {'role': 'system', 'content': system},
      {
        'role': 'user',
        'content': [
          for (final jpeg in images)
            {
              'type': 'image_url',
              'image_url': {'url': 'data:image/jpeg;base64,${base64Encode(jpeg)}'},
            },
          {'type': 'text', 'text': text},
        ],
      },
    ];
    // Yeni ChatGPT modelleri max_completion_tokens ister; eski modeller ve kendi
    // sunucumuz (vLLM) max_tokens. Reddedilirse öteki adla bir kez daha denenir.
    var field = ownServer ? 'max_tokens' : 'max_completion_tokens';
    for (var attempt = 0;; attempt++) {
      final body = {
        'model': m.id.trim(),
        'messages': messages,
        field: ownServer ? 12000 : 16000,
        if (ownServer) ...{'temperature': 0.1, 'top_p': 0.9, 'repetition_penalty': 1.05, 'frequency_penalty': 0.3},
      };
      try {
        final j = await _json(uri, {'Authorization': 'Bearer ${ownServer ? 'modal' : key}'}, body, firm, limit);
        final choices = (j['choices'] as List?) ?? const [];
        if (choices.isEmpty) return '';
        final content = ((choices.first as Map)['message'] as Map?)?['content'];
        if (content is List) {
          return [
            for (final p in content)
              if (p is Map) (p['text'] ?? '').toString(),
          ].join();
        }
        return (content ?? '').toString();
      } on EngineError catch (e) {
        final low = e.message.toLowerCase();
        if (attempt == 0 && e.status == 400 && low.contains('max_tokens')) {
          field = field == 'max_tokens' ? 'max_completion_tokens' : 'max_tokens';
          continue;
        }
        rethrow;
      }
    }
  }

  // ------------------------------------------------------------------ Modal
  /// Adres "/v1" ile bitiyorsa OpenAI uyumlu görme sunucusu (Qwen3-VL), değilse
  /// kendi materyalinden cevaplayan RAG "sor" adresidir (yalnız metin).
  Future<String> _modal(AiModel m, String address, String system, String text, List<Uint8List> images,
      [Duration? limit]) async {
    final base = address.endsWith('/') ? address.substring(0, address.length - 1) : address;
    if (base.endsWith('/v1')) {
      return _openAiStyle(Uri.parse('$base/chat/completions'), m, '', system, text, images,
          firm: 'Modal', ownServer: true, limit: limit);
    }
    final j = await _json(Uri.parse(base), const {}, {'soru': text}, 'Modal', limit);
    return (j['cevap'] ?? '').toString();
  }

  Future<Map<String, dynamic>> _json(Uri uri, Map<String, String> headers, Map<String, dynamic> body, String firm,
      [Duration? limit]) async {
    final HttpReply r;
    try {
      r = await _post(uri, headers, jsonEncode(body), limit ?? timeout);
    } on EngineError catch (e) {
      throw EngineError('$firm: ${e.message}', status: e.status, timedOut: e.timedOut);
    } on TimeoutException {
      throw EngineError('$firm: süresinde cevap gelmedi.', timedOut: true);
    }
    if (r.status == 401 || r.status == 403) {
      throw EngineError('$firm anahtarı geçersiz ya da yetkisiz (HTTP ${r.status}).', status: r.status);
    }
    if (r.status == 429) throw EngineError('$firm: kota doldu ya da çok istek (HTTP 429).', status: 429);
    if (r.status == 404) throw EngineError('$firm: model ya da adres bulunamadı (HTTP 404).', status: 404);
    if (r.status < 200 || r.status >= 300) {
      final head = r.body.length > 240 ? r.body.substring(0, 240) : r.body;
      throw EngineError('$firm hatası (HTTP ${r.status}): $head', status: r.status);
    }
    try {
      final decoded = jsonDecode(r.body);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (_) {}
    throw EngineError('$firm: beklenmeyen cevap biçimi.');
  }
}

// ------------------------------------------------------------------ Gemini sesi (Windows: gemini.Voice; eski GeminiVoice)
const List<String> geminiVoiceModels = ['gemini-3.8-flash-tts', 'gemini-3.8-flash-lite-tts'];
const String geminiVoiceName = 'Kore';
const int geminiVoiceRate = 24000;
const Duration geminiVoiceModelLimit = Duration(seconds: 8);
const double geminiVoiceBudget = 12; // sn
const double geminiVoiceCooldown = 300; // sn

/// Gemini 3.8 TTS isteği: metin parts[].text içinde, ses speechConfig.voiceConfig.voice altında.
Map<String, dynamic> geminiVoiceBody(String text, [String voice = geminiVoiceName]) => {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': text},
          ],
        },
      ],
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {
          'voiceConfig': {'voice': voice},
        },
      },
    };

/// Cevaptaki ses (candidates[0].content.parts[].inlineData.data, base64): (16 bit PCM, örnekleme hızı); yoksa null.
(Uint8List, int)? geminiVoiceAudio(Map<String, dynamic> obj) {
  final candidates = (obj['candidates'] as List?) ?? const [];
  if (candidates.isEmpty) return null;
  final parts = (((candidates.first as Map)['content'] as Map?)?['parts'] as List?) ?? const [];
  for (final p in parts) {
    if (p is! Map) continue;
    final inline = (p['inlineData'] ?? p['inline_data']) as Map?;
    final data = inline?['data'];
    if (data is String && data.isNotEmpty) {
      final raw = base64Decode(data);
      if (raw.length > 44 && raw[0] == 0x52 && raw[1] == 0x49 && raw[2] == 0x46 && raw[3] == 0x46) {
        final rate = raw[24] | (raw[25] << 8) | (raw[26] << 16) | (raw[27] << 24);
        return (Uint8List.sublistView(raw, 44), rate > 0 ? rate : geminiVoiceRate);
      }
      return (raw, geminiVoiceRate);
    }
  }
  return null;
}

/// Cevapları Gemini sesiyle okur. Hata olursa null (telefonun sesine dönülür); hepsi başarısızsa 5 dakika denenmez.
class GeminiVoice {
  GeminiVoice({HttpPost? post, double Function()? clock})
      : _post = post ?? _ioPost,
        _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch / 1000.0);

  final HttpPost _post;
  final double Function() _clock;
  double disabledUntil = 0;

  Future<(Uint8List, int)?> speakPcm(String text, List<String> keys) async {
    final usable = <String>[];
    for (final k in keys) {
      final key = k.trim();
      if (key.isNotEmpty && !usable.contains(key)) usable.add(key);
    }
    if (usable.isEmpty || _clock() < disabledUntil) return null;
    final body = jsonEncode(geminiVoiceBody(text));
    final started = _clock();
    var attempts = 0;
    for (final key in usable) {
      var over = false;
      for (final model in geminiVoiceModels) {
        if (attempts > 0 && _clock() - started >= geminiVoiceBudget) {
          over = true;
          break;
        }
        attempts++;
        try {
          final r = await _post(Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent'),
              {'x-goog-api-key': key}, body, geminiVoiceModelLimit);
          if (r.status == 401 || r.status == 403) break; // anahtar geçersiz: bu anahtarla başka model denenmez
          if (r.status < 200 || r.status >= 300) continue;
          final decoded = jsonDecode(r.body);
          final audio = decoded is Map ? geminiVoiceAudio(decoded.cast<String, dynamic>()) : null;
          if (audio != null) {
            disabledUntil = 0;
            return audio;
          }
        } on TimeoutException {
          continue;
        } on EngineError catch (e) {
          if (e.status == 0 && !e.timedOut) return null; // internet yok: başka anahtar da çalışmaz (süre tutulmaz)
        } catch (_) {
          continue;
        }
      }
      if (over) break;
    }
    disabledUntil = _clock() + geminiVoiceCooldown;
    return null;
  }
}

/// Tek firma sırasında model sırası (Windows: answers.file_order; eski orderFor): yakın zamanda süresinde cevap vermeyen ya da 429 döndüren
/// modeller sona alınır (hepsi öyleyse sıra değişmez); en son cevap veren model ([last]: "ad|model") öne alınır.
List<AiModel> sinavChainOrder(List<AiModel> models, Map<String, double> slowUntil, double now, String last) {
  String ident(AiModel m) => '${m.firm.name}|${m.id}';
  final fine = [for (final m in models) if ((slowUntil[ident(m)] ?? 0) <= now) m];
  final slow = [for (final m in models) if ((slowUntil[ident(m)] ?? 0) > now) m];
  if (fine.isEmpty) return List.of(models);
  final at = fine.indexWhere((m) => sinavOrderTag(m) == last);
  if (at > 0) fine.insert(0, fine.removeAt(at));
  return [...fine, ...slow];
}

/// Saklanan model etiketi: ad ve model (anahtar yazılmaz).
String sinavOrderTag(AiModel m) => '${m.name}|${m.id}';

/// Yarışta bir modelin cevabı.
class RaceAnswer {
  const RaceAnswer(this.model, this.text, {this.notes = const [], this.localSay = ''});
  final AiModel model;
  final String text;

  /// Cevabın notları (yerel model: kimin cevapladığı, farklı dediği sorular; Windows: Reply.notes).
  final List<String> notes;

  /// "Son sırada" yerel modelin farklı dediği sorular (söylenecek cümle; Windows: Reply.local_say).
  final String localSay;

  RaceAnswer withNotes(List<String> notes, {String? localSay}) =>
      RaceAnswer(model, text, notes: notes, localSay: localSay ?? this.localSay);
}

/// [models] listesine AYNI ANDA sorar (Sınav).
///
/// İlk gelen cevap `onAnswer(cevap, first: true, speak: true)` ile hemen
/// bildirilir. [override] açıksa, üstünlük sırası daha yüksek (rank daha küçük)
/// bir model sonradan cevap verince `onAnswer(cevap, first: false, speak: reread)`
/// çağrılır ve o cevap geçerli olur. En çok [count] cevap değerlendirilir; ilk
/// cevaptan sonra en çok [wait] beklenir; en üst sıradaki model cevap verdiyse
/// beklenmez. Dönüş: geçerli cevap. Hiçbiri cevap vermezse son hata fırlatılır.
Future<RaceAnswer> raceModels(
  List<AiModel> models,
  Future<String> Function(AiModel model) ask, {
  int count = 2,
  bool override = true,
  bool reread = true,
  Duration wait = const Duration(seconds: 30),
  void Function(RaceAnswer answer, {required bool first, required bool speak})? onAnswer,
  void Function(AiModel model, Object error)? onError,
  bool Function()? cancelled,
}) {
  if (models.isEmpty) return Future<RaceAnswer>.error(const EngineError('İşaretli model yok.'));
  final done = Completer<RaceAnswer>();
  final topRank = models.map((m) => m.rank).reduce((a, b) => a < b ? a : b);
  final need = count < 1 ? 1 : count;
  RaceAnswer? best;
  Object? lastError;
  var answered = 0;
  var failed = 0;
  Timer? waitTimer;

  void finish() {
    if (done.isCompleted) return;
    waitTimer?.cancel();
    final b = best;
    if (b != null) {
      done.complete(b);
    } else {
      done.completeError(lastError ?? const EngineError('Hiçbir model cevap vermedi.'));
    }
  }

  for (final m in models) {
    Future<String>.sync(() => ask(m)).then((text) {
      if (done.isCompleted) return;
      if (cancelled?.call() ?? false) {
        best = null;
        lastError = const EngineError('Durduruldu.');
        finish();
        return;
      }
      answered++;
      final answer = RaceAnswer(m, text);
      final current = best;
      if (current == null) {
        best = answer;
        onAnswer?.call(answer, first: true, speak: true);
        if (wait > Duration.zero) waitTimer = Timer(wait, finish);
      } else if (override && m.rank < current.model.rank) {
        best = answer;
        onAnswer?.call(answer, first: false, speak: reread);
      }
      if (answered >= need || best!.model.rank <= topRank || wait <= Duration.zero || answered + failed >= models.length) {
        finish();
      }
    }, onError: (Object e) {
      if (done.isCompleted) return;
      failed++;
      lastError = e;
      onError?.call(m, e);
      if (answered + failed >= models.length) finish();
    });
  }
  return done.future;
}

/// Sınav, tek firma seçiliyken (Windows'taki "Yalnız Gemini / Claude / ChatGPT / Modal"): firmanın
/// dolu yuvaları SIRAYLA denenir; cevap veremeyen modelden sonrakine geçilir. Bütün modeller geçici
/// bir hata verdiyse (ağ, kota, sunucu hatası, boş cevap) sıra [rounds] kez denenir. [valid] verilirse
/// cevap ona uymuyorsa (ör. cevap satırı yok) "boş cevap" sayılır. Hiçbiri cevap vermezse son hata.
Future<RaceAnswer> chainModels(
  List<AiModel> models,
  Future<String> Function(AiModel model) ask, {
  bool Function(String text)? valid,
  bool Function()? cancelled,
  void Function(AiModel model, Object error)? onError,
  int rounds = 2,
  Duration pause = const Duration(seconds: 2),
}) async {
  if (models.isEmpty) throw const EngineError('Seçili yapay zekanın anahtarı ya da modeli girilmemiş.');
  Object? last;
  for (var round = 0; round < rounds; round++) {
    var retry = false;
    for (final m in models) {
      if (cancelled?.call() ?? false) throw const EngineError('Durduruldu.');
      try {
        final text = await ask(m);
        if (valid != null && !valid(text)) throw const EngineError('Model cevap satırı vermedi.', status: -1);
        return RaceAnswer(m, text);
      } catch (e) {
        last = e;
        onError?.call(m, e);
        final status = e is EngineError ? e.status : 0;
        // Anahtar hatası tek modelde beklemeden bildirilir.
        if ((status == 401 || status == 403) && models.length == 1) rethrow;
        retry = retry || status <= 0 || status == 429 || (status >= 500 && status <= 504);
      }
    }
    if (!retry || round + 1 >= rounds) break;
    await Future<void>.delayed(pause);
  }
  throw last ?? const EngineError('Yapay zeka cevap vermedi.');
}

/// [models] listesini sırayla dener (Eğitim): ilk başarılı cevap döner.
/// Hepsi başarısızsa son hata fırlatılır.
Future<RaceAnswer> firstAnswer(
  List<AiModel> models,
  Future<String> Function(AiModel model) ask, {
  void Function(AiModel model, Object error)? onError,
}) async {
  if (models.isEmpty) throw const EngineError('İşaretli model yok.');
  Object? last;
  for (final m in models) {
    try {
      return RaceAnswer(m, await ask(m));
    } catch (e) {
      last = e;
      onError?.call(m, e);
    }
  }
  throw last ?? const EngineError('Hiçbir model cevap vermedi.');
}

/// Sınav bölümünde modele verilen talimat: kısa ve net cevap.
const sinavSystem = 'Sen Türkçe konuşan bir sınav çözme asistanısın (ALES, YDS, YÖKDİL, açıköğretim ve benzeri). '
    'Kullanıcı sana bir soru yazar ya da soru sayfasının fotoğrafını gönderir. Fotoğraf varsa soruları fotoğraftan oku; '
    'birlikte gelen "OCR metni" hatalı olabilir, fotoğrafla çelişirse fotoğrafa güven. '
    'Her soruyu sessizce, adım adım ve dikkatle çöz; kökteki olumsuz ifadelere (değildir, yanlıştır, olamaz) dikkat et. '
    'Çoktan seçmeli her soru için TEK satır yaz: "Soru <numara>: <harf> şıkkı — <en çok bir cümle gerekçe>". '
    'Soru numarası görünmüyorsa "Cevap: <harf> şıkkı — <gerekçe>" yaz. Emin değilsen en olası şıkkı seç. '
    'Test sorusu değilse soruyu kısa ve doğru biçimde, en çok üç cümleyle cevapla. '
    'Uzun çözüm, giriş cümlesi, markdown ve madde işareti yazma.';

/// Eğitim bölümünde modele verilen talimat: öğretmen gibi açıkla.
const egitimSystem = 'Sen sabırlı bir Türkçe öğretmensin. Öğrenci çoktan seçmeli bir soruyu cevapladı. '
    'Doğru cevabın neden doğru olduğunu, öğrencinin seçtiği şık yanlışsa neden yanlış olduğunu sade bir dille açıkla. '
    'Önce temel kavramı bir cümleyle hatırlat, sonra gerekçeyi ver, en sonda akılda kalacak kısa bir ipucu yaz. '
    'En çok altı cümle; markdown ve madde işareti kullanma. Bilmediğin bilgiyi uydurma. '
    'Öğrenci ek soru sorarsa aynı soruya bağlı kalarak kısa ve anlaşılır cevap ver.';
