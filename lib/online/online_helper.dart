/// Çevrimiçi yardım (isteğe bağlı): internet varken
///  * anahtarsız web araması (DuckDuckGo) ve Vikipedi,
///  * OpenAI uyumlu bir sohbet modeli (Gemini, Groq, OpenRouter ya da özel adres)
/// kullanılır. İnternet yoksa ya da ayar kapalıysa uygulama tamamen çevrimdışı çalışır.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

class OnlinePreset {
  const OnlinePreset(this.id, this.label, this.url, this.model);
  final String id, label, url, model;
}

const onlinePresets = <OnlinePreset>[
  OnlinePreset('gemini', 'Gemini (Google, ücretsiz kullanım hakkı)',
      'https://generativelanguage.googleapis.com/v1beta/openai', 'gemini-2.5-flash'),
  OnlinePreset('groq', 'Groq (ücretsiz kullanım hakkı)', 'https://api.groq.com/openai/v1', 'llama-3.3-70b-versatile'),
  OnlinePreset('openrouter', 'OpenRouter', 'https://openrouter.ai/api/v1', 'deepseek/deepseek-chat'),
  OnlinePreset('ozel', 'Özel adres (OpenAI uyumlu)', '', ''),
];

OnlinePreset presetFor(String id) => onlinePresets.firstWhere((p) => p.id == id, orElse: () => onlinePresets.first);

class OnlineError implements Exception {
  OnlineError(this.message);
  final String message;
  @override
  String toString() => message;
}

class WebHit {
  const WebHit(this.title, this.url, this.text);
  final String title, url, text;
}

const _ua = 'Mozilla/5.0 (Linux; Android 14) EgitimAsistani/1.0 (kisisel ders asistani)';

/// İnternete erişilebiliyor mu (kısa denetim).
Future<bool> hasInternet() async {
  try {
    final r = await InternetAddress.lookup('wikipedia.org').timeout(const Duration(seconds: 4));
    return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}

Future<String> _get(Uri uri, {Duration timeout = const Duration(seconds: 15)}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.userAgentHeader, _ua);
    req.headers.set(HttpHeaders.acceptLanguageHeader, 'tr,en;q=0.8');
    final res = await req.close().timeout(timeout);
    if (res.statusCode >= 400) throw OnlineError('Sayfa açılamadı (${res.statusCode})');
    final bytes = await res.fold<List<int>>(<int>[], (a, b) => a..addAll(b)).timeout(timeout);
    return utf8.decode(bytes, allowMalformed: true);
  } finally {
    client.close(force: true);
  }
}

/// OpenAI uyumlu sohbet modeli.
class OnlineModel {
  OnlineModel({required this.url, required this.model, required this.key, this.label = ''});
  final String url, model, key, label;

  bool get ready => url.isNotEmpty && model.isNotEmpty && key.isNotEmpty;

  Future<String> chat(String system, String user, {int maxTokens = 1500}) async {
    if (!ready) throw OnlineError('Çevrimiçi model ayarlanmamış (adres, model ya da anahtar eksik).');
    final base = url.replaceAll(RegExp(r'/+$'), '');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$base/chat/completions'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode({
        'model': model,
        'temperature': 0.2,
        'max_tokens': maxTokens,
        'messages': [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': user},
        ],
      })));
      final res = await req.close().timeout(const Duration(seconds: 120));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) throw OnlineError(_explain(res.statusCode, body));
      final m = jsonDecode(body) as Map<String, dynamic>;
      final choices = m['choices'] as List?;
      final content = choices == null || choices.isEmpty ? null : ((choices.first as Map)['message'] as Map?)?['content'];
      if (content == null || '$content'.trim().isEmpty) throw OnlineError('Çevrimiçi model boş cevap verdi.');
      return '$content'.trim();
    } on SocketException {
      throw OnlineError('İnternete bağlanılamadı.');
    } on TimeoutException {
      throw OnlineError('Çevrimiçi model zamanında cevap vermedi.');
    } finally {
      client.close(force: true);
    }
  }

  static String _explain(int code, String body) {
    final msg = RegExp(r'"message"\s*:\s*"([^"]{1,200})').firstMatch(body)?.group(1) ?? '';
    final text = switch (code) {
      400 => 'İstek kabul edilmedi (model adı doğru mu?) $msg',
      401 || 403 => 'API anahtarı geçersiz ya da bu modele izin yok. $msg',
      404 => 'Adres ya da model bulunamadı. $msg',
      429 => 'Kullanım hakkı doldu; biraz sonra tekrar dene. $msg',
      _ => 'Çevrimiçi model hatası ($code). $msg',
    };
    return text.trim();
  }
}

/// Anahtarsız arama: Vikipedi (Türkçe, sonra İngilizce) ve DuckDuckGo'daki ilk sayfalar.
Future<List<WebHit>> searchWeb(String query, {int pages = 2}) async {
  final hits = <WebHit>[];
  for (final lang in const ['tr', 'en']) {
    try {
      hits.addAll(await _wikipedia(query, lang));
    } catch (_) {}
    if (hits.isNotEmpty) break;
  }
  try {
    hits.addAll(await _duck(query, pages, skip: hits.map((h) => h.url).toSet()));
  } catch (_) {}
  return hits;
}

Future<List<WebHit>> _wikipedia(String q, String lang) async {
  final s = jsonDecode(await _get(Uri.https('$lang.wikipedia.org', '/w/api.php',
      {'action': 'query', 'list': 'search', 'srsearch': q, 'format': 'json', 'srlimit': '2'}))) as Map<String, dynamic>;
  final results = ((s['query'] as Map?)?['search'] as List?) ?? const [];
  final out = <WebHit>[];
  for (final r in results.take(2)) {
    final title = (r as Map)['title'] as String;
    final e = jsonDecode(await _get(Uri.https('$lang.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'extracts',
      'explaintext': '1',
      'exchars': '3500',
      'titles': title,
      'format': 'json',
    }))) as Map<String, dynamic>;
    final pages = ((e['query'] as Map?)?['pages'] as Map?)?.values ?? const [];
    for (final p in pages) {
      final text = ((p as Map)['extract'] as String?)?.trim() ?? '';
      if (text.length > 80) {
        out.add(WebHit('Vikipedi · $title', 'https://$lang.wikipedia.org/wiki/${Uri.encodeComponent(title.replaceAll(' ', '_'))}', text));
      }
    }
  }
  return out;
}

Future<List<WebHit>> _duck(String q, int n, {Set<String> skip = const {}}) async {
  final html = await _get(Uri.https('html.duckduckgo.com', '/html/', {'q': q}));
  final out = <WebHit>[];
  for (final m in RegExp(r'class="result__a"[^>]*href="([^"]+)"[^>]*>(.*?)</a>', dotAll: true).allMatches(html)) {
    if (out.length >= n) break;
    var link = m.group(1)!.replaceAll('&amp;', '&');
    final uddg = RegExp(r'[?&]uddg=([^&]+)').firstMatch(link)?.group(1);
    if (uddg != null) link = Uri.decodeComponent(uddg);
    if (link.startsWith('//')) link = 'https:$link';
    if (!link.startsWith('http') || skip.contains(link) || link.contains('duckduckgo.com')) continue;
    final title = _stripTags(m.group(2)!);
    try {
      final text = _mainText(await _get(Uri.parse(link), timeout: const Duration(seconds: 12)));
      if (text.length > 200) out.add(WebHit(title, link, text.length > 3500 ? text.substring(0, 3500) : text));
    } catch (_) {}
  }
  return out;
}

String _stripTags(String s) => s
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&nbsp;', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Sayfanın asıl metni: betik, stil, menü ve alt bilgi atılır; paragraflar birleştirilir.
String _mainText(String html) {
  final h = html.replaceAll(RegExp(r'<(script|style|nav|header|footer|aside|noscript)[^>]*>.*?</\1>', dotAll: true, caseSensitive: false), ' ');
  final paras = [
    for (final m in RegExp(r'<(p|li|h[1-4])[^>]*>(.*?)</\1>', dotAll: true, caseSensitive: false).allMatches(h))
      _stripTags(m.group(2)!),
  ].where((t) => t.length > 40).toList();
  return paras.isNotEmpty ? paras.join('\n') : _stripTags(h);
}
