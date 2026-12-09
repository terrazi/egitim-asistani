import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'answerer.dart';
import 'index_store.dart';
import 'llm_engine.dart';

/// Buluttaki (Modal) RAG beynine bağlanan cevaplayıcı.
///
/// İnternet varken kullanılır: soruyu olduğu gibi Modal'daki `/sor` uç noktasına
/// yollar; arama + üretim tamamen sunucuda yapılır (kullanıcının tüm materyali
/// orada). Dönen {cevap, kaynaklar} yerel [Answer] yapısına çevrilir, böylece
/// mevcut cevap kartı hiç değişmeden çalışır.
///
/// Ağ/sunucu hatasında [answer] istisna fırlatır; çağıran taraf yerel
/// (cihaz-içi) cevaplayıcıya düşer. Yeni paket gerektirmez (dart:io).
class CloudAnswerer {
  CloudAnswerer({required this.baseUrl});

  /// Modal 'sor' adresi, ör. https://terrazi--tutor-rag-sor.us-east.modal.run
  String baseUrl;

  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 25);

  int _run = 0;

  /// Süren isteği geçersiz kılar (yeni soru sorulunca).
  void cancel() => _run++;

  Future<Answer> answer(
    String question, {
    List<ChatTurn> history = const [],
    void Function(String sentence)? onSpeak,
  }) async {
    final run = ++_run;
    final data = await _post(question); // hata olursa fırlatır -> çağıran yerele düşer
    if (run != _run) return const Answer(mode: AnswerMode.uretken);

    final cevap = (data['cevap'] as String?)?.trim() ?? '';
    if (cevap.isEmpty) {
      throw const _CloudError('Sunucudan boş cevap döndü.');
    }

    final sources = <SourceRef>[];
    final ks = (data['kaynaklar'] as List?) ?? const [];
    for (var i = 0; i < ks.length; i++) {
      final k = (ks[i] as Map).cast<String, dynamic>();
      final ders = (k['ders'] ?? '').toString();
      final ref = (k['ref'] ?? '').toString();
      sources.add(SourceRef(
        n: i + 1,
        chunk: ChunkRow(
          id: -1 - i,
          docId: -1,
          docTitle: ders.isEmpty ? 'Kaynak' : ders,
          page: 0,
          heading: ref,
          text: ref,
        ),
        quote: ref,
      ));
    }

    final sentences = [
      for (final t in _splitSentences(cevap)) AnswerSentence(t),
    ];
    for (final sct in sentences) {
      onSpeak?.call(sct.text);
    }

    return Answer(mode: AnswerMode.uretken, sentences: sentences, sources: sources);
  }

  Future<Map<String, dynamic>> _post(String soru) async {
    final uri = Uri.parse(baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl);
    HttpClientRequest req;
    try {
      req = await _client.postUrl(uri);
    } on SocketException catch (e) {
      throw _CloudError('İnternete ulaşılamadı: ${e.message}');
    }
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode({'soru': soru})));
    final HttpClientResponse resp;
    try {
      resp = await req.close().timeout(const Duration(seconds: 600));
    } on TimeoutException {
      throw const _CloudError('Sunucu zaman aşımına uğradı (model uyanıyor olabilir).');
    }
    final body = await resp.transform(utf8.decoder).join();
    if (resp.statusCode != 200) {
      final head = body.length > 200 ? body.substring(0, 200) : body;
      throw _CloudError('Sunucu hatası (HTTP ${resp.statusCode}): $head');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map) throw const _CloudError('Beklenmeyen cevap biçimi.');
    return decoded.cast<String, dynamic>();
  }

  /// Basit cümle bölme (noktalama sonrası). Boş parçalar atılır.
  static List<String> _splitSentences(String text) {
    final parts = text.split(RegExp(r'(?<=[.!?…])\s+'));
    final out = <String>[];
    for (final p in parts) {
      final t = p.trim();
      if (t.isNotEmpty) out.add(t);
    }
    return out.isEmpty ? [text.trim()] : out;
  }

  void dispose() => _client.close(force: true);
}

/// Firma modelinden (Gemini, Claude, ChatGPT, Modal) gelen düz metni cevap
/// kartına çevirir. Her satır ayrı tutulur (çok sorulu sayfada "Soru 1: …",
/// "Soru 2: …" alt alta görünsün); [note] kartın başında kalın yazılır.
Answer cloudTextAnswer(String text, {String? note, String label = 'Yapay zeka · internet'}) {
  final lines = [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  return Answer(
    mode: AnswerMode.uretken,
    label: label,
    note: note,
    sentences: [
      for (var i = 0; i < lines.length; i++) AnswerSentence(i + 1 < lines.length ? '${lines[i]}\n' : lines[i]),
    ],
  );
}

class _CloudError implements Exception {
  const _CloudError(this.message);
  final String message;
  @override
  String toString() => message;
}
