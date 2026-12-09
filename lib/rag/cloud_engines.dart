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
  const EngineError(this.message, {this.status = 0});
  final String message;
  final int status;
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
  }) async {
    // Sınav taramasında birden çok kare aynı istekte gider (zaman sırasıyla).
    final images = <Uint8List>[...?jpegs, if (jpeg != null) jpeg];
    if (key.trim().isEmpty) throw EngineError('${model.firm.label}: ${model.firm.keyLabel.toLowerCase()} girilmemiş.');
    final raw = switch (model.firm) {
      AiFirm.gemini => await _gemini(model, key.trim(), system, text, images),
      AiFirm.claude => await _claude(model, key.trim(), system, text, images),
      AiFirm.openai => await _openAiStyle(
          Uri.parse('https://api.openai.com/v1/chat/completions'), model, key.trim(), system, text, images,
          firm: 'ChatGPT'),
      AiFirm.modal => await _modal(model, key.trim(), system, text, images),
    };
    final clean = stripReasoning(raw);
    if (clean.isEmpty) throw EngineError('${model.label} boş cevap verdi.');
    return clean;
  }

  // ------------------------------------------------------------------ Gemini
  Future<String> _gemini(AiModel m, String key, String system, String text, List<Uint8List> images) async {
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/${m.id.trim()}:generateContent');
    final body = {
      if (system.isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': system},
          ],
        },
      'contents': [
        {
          'role': 'user',
          'parts': [
            for (final jpeg in images)
              {
                'inlineData': {'mimeType': 'image/jpeg', 'data': base64Encode(jpeg)},
              },
            {'text': text},
          ],
        },
      ],
    };
    final j = await _json(uri, {'x-goog-api-key': key}, body, 'Gemini');
    final candidates = (j['candidates'] as List?) ?? const [];
    if (candidates.isEmpty) return '';
    final parts = (((candidates.first as Map)['content'] as Map?)?['parts'] as List?) ?? const [];
    return [
      for (final p in parts)
        if (p is Map && p['thought'] != true) (p['text'] ?? '').toString(),
    ].join();
  }

  // ------------------------------------------------------------------ Claude
  Future<String> _claude(AiModel m, String key, String system, String text, List<Uint8List> images) async {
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
    List<Uint8List> images, {
    required String firm,
    bool ownServer = false,
  }) async {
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
        final j = await _json(uri, {'Authorization': 'Bearer ${ownServer ? 'modal' : key}'}, body, firm);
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
  Future<String> _modal(AiModel m, String address, String system, String text, List<Uint8List> images) async {
    final base = address.endsWith('/') ? address.substring(0, address.length - 1) : address;
    if (base.endsWith('/v1')) {
      return _openAiStyle(Uri.parse('$base/chat/completions'), m, '', system, text, images, firm: 'Modal', ownServer: true);
    }
    final j = await _json(Uri.parse(base), const {}, {'soru': text}, 'Modal');
    return (j['cevap'] ?? '').toString();
  }

  Future<Map<String, dynamic>> _json(Uri uri, Map<String, String> headers, Map<String, dynamic> body, String firm) async {
    final HttpReply r;
    try {
      r = await _post(uri, headers, jsonEncode(body), timeout);
    } on EngineError catch (e) {
      throw EngineError('$firm: ${e.message}', status: e.status);
    } on TimeoutException {
      throw EngineError('$firm: süresinde cevap gelmedi.');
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

/// Yarışta bir modelin cevabı.
class RaceAnswer {
  const RaceAnswer(this.model, this.text);
  final AiModel model;
  final String text;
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
