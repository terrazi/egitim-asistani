/// Kaynaklara göre cevaplama (Windows programındaki sk/sources.py + sk/gemini.py kaynak deposu çağrılarının
/// karşılığı): kitaplar ve notlar Gemini'nin dosya arama deposuna yüklenir; sorular bu kaynaklara bakılarak
/// cevaplanır. Depo Google'da, anahtara bağlı durur: aynı Gemini anahtarıyla Windows programından yüklenen
/// kaynaklar telefonda da (ve tersi) kullanılır. Depo adı üç sürümde aynıdır.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

const String sourceStoreTitle = 'Sesli Kontrol Kaynaklar';
const int maxSourceBytes = 100000000;
const int maxSourceSection = 20;

/// Bölüm deposunun adı; 0: bütün bölümler için ortak depo.
String storeTitle(int section) => section > 0 ? '$sourceStoreTitle - Bölüm $section' : sourceStoreTitle;

const Map<String, String> _mime = {
  'pdf': 'application/pdf',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'txt': 'text/plain',
  'md': 'text/markdown',
};

/// Yüklenebilen dosya türünün MIME adı; desteklenmiyorsa null.
String? sourceMime(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? null : _mime[name.substring(dot + 1).toLowerCase()];
}

String sourceSizeText(int? bytes) {
  if (bytes == null) return '';
  if (bytes >= 1000000) return '${(bytes / 1e6).toStringAsFixed(1)} MB';
  return '${(bytes / 1e3).ceil()} KB';
}

class SourceError implements Exception {
  const SourceError(this.message, {this.status = 0});
  final String message;
  final int status;
  @override
  String toString() => message;
}

class SourceDoc {
  const SourceDoc({required this.id, required this.title, required this.state, this.bytes});
  final String id;
  final String title;

  /// STATE_ACTIVE (kullanılabilir), STATE_PENDING (Google işliyor), STATE_FAILED.
  final String state;
  final int? bytes;

  String get stateText => switch (state) {
        'STATE_ACTIVE' => 'hazır',
        'STATE_PENDING' => 'Google işliyor',
        'STATE_FAILED' => 'Google işleyemedi',
        _ => 'durumu bilinmiyor',
      };
}

/// Gemini dosya arama deposu çağrıları.
class SourceApi {
  SourceApi({this.base = 'https://generativelanguage.googleapis.com/v1beta'});

  /// Sınamada yerel bir sunucunun adresi verilir.
  final String base;

  String get uploadBase {
    final i = base.lastIndexOf('/');
    return '${base.substring(0, i)}/upload/${base.substring(i + 1)}';
  }

  Future<({int status, HttpHeaders headers, List<int> body})> _call(
    String method,
    String url,
    String key, {
    List<int>? body,
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    try {
      final req = await client.openUrl(method, Uri.parse(url)).timeout(timeout);
      req.headers.set('x-goog-api-key', key);
      headers.forEach(req.headers.set);
      if (body != null) {
        req.contentLength = body.length;
        req.add(body);
      }
      final resp = await req.close().timeout(timeout);
      final data = await resp.fold<List<int>>(<int>[], (all, part) => all..addAll(part)).timeout(timeout);
      return (status: resp.statusCode, headers: resp.headers, body: data);
    } on TimeoutException {
      throw const SourceError('Google süresinde cevap vermedi.');
    } on SocketException catch (e) {
      throw SourceError('İnternet bağlantısı yok ya da Google\'a ulaşılamadı: ${e.message}');
    } on HttpException catch (e) {
      throw SourceError('Bağlantı hatası: ${e.message}');
    } finally {
      client.close(force: true);
    }
  }

  static Map<String, dynamic> _decode(List<int> data) {
    try {
      final obj = jsonDecode(utf8.decode(data, allowMalformed: true));
      if (obj is Map) return obj.cast<String, dynamic>();
    } catch (_) {}
    return <String, dynamic>{};
  }

  static Map<String, dynamic> _checked(int status, List<int> data, {String prefix = ''}) {
    final obj = _decode(data);
    if (status >= 200 && status < 300) return obj;
    final message = (((obj['error'] as Map?)?['message']) ?? '').toString().trim();
    final short = message.length > 160 ? message.substring(0, 160) : message;
    if (status == 404) throw SourceError('${prefix}Depo ya da belge bulunamadı (404)${short.isEmpty ? '.' : ': $short'}', status: 404);
    if (status == 401 || status == 403) {
      throw SourceError('${prefix}Gemini anahtarı geçersiz ya da yetkisiz (HTTP $status)${short.isEmpty ? '.' : ': $short'}', status: status);
    }
    if (status == 429) throw SourceError('${prefix}Kota doldu ya da çok istek (HTTP 429).', status: 429);
    throw SourceError('${prefix}Google hatası (HTTP $status)${short.isEmpty ? '.' : ': $short'}', status: status);
  }

  Future<Map<String, dynamic>> _source(String method, String path, String key, {Map<String, dynamic>? body}) async {
    final r = await _call(
      method,
      '$base/$path',
      key,
      body: body == null ? null : utf8.encode(jsonEncode(body)),
      headers: body == null ? const {} : const {'Content-Type': 'application/json'},
    );
    return _checked(r.status, r.body);
  }

  static String _page(String token) => token.isEmpty ? '' : '&pageToken=${Uri.encodeQueryComponent(token)}';

  /// Kullanılacak depo: kayıtlı depo duruyorsa o; yoksa aynı adlı depo; o da yoksa [create] ise yenisi açılır
  /// (değilse boş metin döner).
  Future<String> store(String saved, String title, String key, {bool create = true}) async {
    final known = saved.trim();
    if (known.isNotEmpty) {
      try {
        final name = ((await _source('GET', known, key))['name'] ?? '').toString().trim();
        return name.isEmpty ? known : name;
      } on SourceError catch (e) {
        if (e.status != 400 && e.status != 403 && e.status != 404) rethrow;
      }
    }
    var token = '';
    for (var pages = 0; pages < 10; pages++) {
      final obj = await _source('GET', 'fileSearchStores?pageSize=20${_page(token)}', key);
      for (final item in (obj['fileSearchStores'] as List?) ?? const []) {
        if (item is Map && (item['displayName'] ?? '').toString() == title && (item['name'] ?? '').toString().isNotEmpty) {
          return item['name'].toString();
        }
      }
      token = (obj['nextPageToken'] ?? '').toString().trim();
      if (token.isEmpty) break;
    }
    if (!create) return '';
    final name = ((await _source('POST', 'fileSearchStores', key, body: {'displayName': title}))['name'] ?? '').toString().trim();
    if (name.isEmpty) throw const SourceError('Kaynak deposu açıldı ama adı okunamadı.');
    return name;
  }

  /// Depodaki belgeler (sayfa sayfa okunur).
  Future<List<SourceDoc>> documents(String store, String key) async {
    final out = <SourceDoc>[];
    var token = '';
    for (var pages = 0; pages < 50; pages++) {
      final obj = await _source('GET', '$store/documents?pageSize=20${_page(token)}', key);
      for (final item in (obj['documents'] as List?) ?? const []) {
        if (item is! Map) continue;
        final id = (item['name'] ?? '').toString().trim();
        if (id.isEmpty) continue;
        out.add(SourceDoc(
          id: id,
          title: (item['displayName'] ?? '').toString(),
          state: (item['state'] ?? 'STATE_UNSPECIFIED').toString().toUpperCase(),
          bytes: int.tryParse((item['sizeBytes'] ?? '').toString().trim()),
        ));
      }
      token = (obj['nextPageToken'] ?? '').toString().trim();
      if (token.isEmpty) break;
    }
    return out;
  }

  /// Belgeyi (parçalarıyla) depodan siler; zaten yoksa silinmiş sayılır.
  Future<void> deleteDocument(String id, String key) async {
    try {
      await _source('DELETE', '$id?force=true', key);
    } on SourceError catch (e) {
      if (e.status != 404) rethrow;
    }
  }

  /// Yükleme işlemi cevabı: (adı, bitti mi, hata iletisi).
  static (String, bool, String) parseOperation(Map<String, dynamic> raw) {
    final obj = raw['operation'] is Map ? (raw['operation'] as Map).cast<String, dynamic>() : raw;
    final name = (obj['name'] ?? '').toString().trim();
    var error = '';
    if (obj['error'] is Map) {
      final message = ((obj['error'] as Map)['message'] ?? '').toString().trim();
      error = message.isEmpty ? 'Google dosyayı işleyemedi' : (message.length > 200 ? message.substring(0, 200) : message);
    }
    return (name.contains('operations/') ? name : '', obj['done'] == true || error.isNotEmpty, error);
  }

  /// Dosyayı kaynak deposuna yükler; Google arka planda parçalayıp dizinler. Dönüş: [parseOperation] gibi.
  Future<(String, bool, String)> upload(List<int> data, String mime, String title, String store, String key) async {
    final start = await _call(
      'POST',
      '$uploadBase/$store:uploadToFileSearchStore',
      key,
      body: utf8.encode(jsonEncode({'displayName': title, 'mimeType': mime})),
      headers: {
        'X-Goog-Upload-Protocol': 'resumable',
        'X-Goog-Upload-Command': 'start',
        'X-Goog-Upload-Header-Content-Length': '${data.length}',
        'X-Goog-Upload-Header-Content-Type': mime,
        'Content-Type': 'application/json',
      },
    );
    _checked(start.status, start.body, prefix: 'Yükleme başlatılamadı: ');
    final target = (start.headers.value('x-goog-upload-url') ?? '').trim();
    if (target.isEmpty) throw SourceError('Yükleme adresi gelmedi.', status: start.status);
    // Yükleme süresi: 120 sn + MB başına 10 sn.
    final limit = Duration(seconds: 120 + (data.length / 1000000 * 10).ceil());
    final done = await _call(
      'POST',
      target,
      key,
      body: data,
      headers: {'Content-Type': mime, 'X-Goog-Upload-Offset': '0', 'X-Goog-Upload-Command': 'upload, finalize'},
      timeout: limit,
    );
    return parseOperation(_checked(done.status, done.body, prefix: 'Dosya yüklenemedi: '));
  }

  /// Dosyayı Gemini'ye yükler (Files API; Google 48 saat saklar; Windows: gemini.upload_file). Dönüş: isteğe yazılacak dosya adresi.
  Future<String> uploadFile(List<int> data, String mime, String name, String key,
      {Duration pause = const Duration(seconds: 2)}) async {
    final start = await _call(
      'POST',
      '$uploadBase/files',
      key,
      body: utf8.encode(jsonEncode({
        'file': {'displayName': name},
      })),
      headers: {
        'X-Goog-Upload-Protocol': 'resumable',
        'X-Goog-Upload-Command': 'start',
        'X-Goog-Upload-Header-Content-Length': '${data.length}',
        'X-Goog-Upload-Header-Content-Type': mime,
        'Content-Type': 'application/json',
      },
    );
    _checked(start.status, start.body, prefix: 'Yükleme başlatılamadı: ');
    final target = (start.headers.value('x-goog-upload-url') ?? '').trim();
    if (target.isEmpty) throw SourceError('Yükleme adresi gelmedi.', status: start.status);
    final limit = Duration(seconds: 120 + (data.length / 1000000 * 10).ceil());
    final done = await _call(
      'POST',
      target,
      key,
      body: data,
      headers: {'Content-Type': mime, 'X-Goog-Upload-Offset': '0', 'X-Goog-Upload-Command': 'upload, finalize'},
      timeout: limit,
    );
    var info = (_checked(done.status, done.body, prefix: 'Dosya yüklenemedi: ')['file'] as Map?)?.cast<String, dynamic>() ?? {};
    var uri = (info['uri'] ?? '').toString();
    var state = (info['state'] ?? 'ACTIVE').toString().toUpperCase();
    final ident = (info['name'] ?? '').toString();
    // Büyük PDF'i Google bir süre işler
    for (var tries = 0; state == 'PROCESSING' && ident.isNotEmpty && tries < 30; tries++) {
      await Future<void>.delayed(pause);
      info = await _source('GET', ident, key);
      uri = (info['uri'] ?? uri).toString();
      state = (info['state'] ?? 'ACTIVE').toString().toUpperCase();
    }
    if (uri.isEmpty || state == 'FAILED') throw const SourceError('Gemini yüklenen dosyayı işleyemedi.');
    return uri;
  }

  /// İşlem bitene kadar sorar. null: bitti ya da öğrenilemedi (son durum belge listesinden okunur); metin: Google'ın hatası.
  Future<String?> waitOperation(String name, String key, Duration limit, {Duration pause = const Duration(seconds: 3)}) async {
    if (name.isEmpty) return null;
    var waited = Duration.zero;
    while (waited < limit) {
      await Future<void>.delayed(pause);
      waited += pause;
      try {
        final (_, done, error) = parseOperation(await _source('GET', name, key));
        if (done) return error.isEmpty ? null : error;
      } on SourceError {
        return null;
      }
    }
    return null;
  }
}

/// Kaynakların durumu ve işlemleri (Sınav > Kaynaklar ekranı ve isteklere eklenen depo adları).
class ExamSources extends ChangeNotifier {
  ExamSources({
    required this.api,
    required this.key,
    required this.section,
    required this.readStores,
    required this.writeStores,
  });

  final SourceApi api;

  /// Gemini anahtarı (Ayarlar > Yapay zeka > Gemini).
  final String Function() key;

  /// Ayarlar'da seçili bölüm (0: yalnız ortak kaynaklar).
  final int Function() section;

  /// Bilinen depo adları (depo başlığı -> depo adı), ayarlarda saklanır.
  final Map<String, String> Function() readStores;
  final Future<void> Function(Map<String, String> stores) writeStores;

  bool busy = false;
  String progress = '';
  String problem = '';

  /// Bölüm numarası -> depodaki belgeler (son [refresh] sonucu).
  final Map<int, List<SourceDoc>> docs = {};

  /// İsteğe eklenecek depolar: ortak depo ve seçili bölümün deposu (bilinenler).
  List<String> get requestStores {
    final stores = readStores();
    return [
      for (final s in {0, section()})
        if ((stores[storeTitle(s)] ?? '').isNotEmpty) stores[storeTitle(s)]!,
    ];
  }

  void _set(String text) {
    progress = text;
    notifyListeners();
  }

  Future<T?> _guard<T>(Future<T> Function(String key) work) async {
    if (busy) return null;
    final k = key().trim();
    if (k.isEmpty) {
      problem = 'Kaynaklar Gemini\'nin dosya deposunda durur: önce Ayarlar > Yapay zeka bölümünde Gemini anahtarını girin.';
      notifyListeners();
      return null;
    }
    busy = true;
    problem = '';
    notifyListeners();
    try {
      return await work(k);
    } on SourceError catch (e) {
      problem = e.message;
      return null;
    } catch (e) {
      problem = 'Beklenmeyen hata: $e';
      return null;
    } finally {
      busy = false;
      progress = '';
      notifyListeners();
    }
  }

  Future<String> _store(int s, String k, {required bool create}) async {
    final stores = Map<String, String>.of(readStores());
    final title = storeTitle(s);
    final name = await api.store(stores[title] ?? '', title, k, create: create);
    if (name != (stores[title] ?? '')) {
      if (name.isEmpty) {
        stores.remove(title);
      } else {
        stores[title] = name;
      }
      await writeStores(stores);
    }
    return name;
  }

  /// Depolara bakar (ortak + seçili bölüm) ve belgeleri listeler. Depo yoksa açmaz.
  Future<void> refresh() => _guard<void>((k) async {
        for (final s in {0, section()}) {
          _set('Gemini deposuna bakılıyor…');
          final store = await _store(s, k, create: false);
          docs[s] = store.isEmpty ? const [] : await api.documents(store, k);
        }
      });

  /// Dosyayı [targetSection] bölümünün deposuna yükler (0: ortak). Aynı adlı eski belge silinir.
  Future<bool> add(String path, String name, int targetSection) async {
    final ok = await _guard<bool>((k) async {
      final mime = sourceMime(name);
      if (mime == null) throw SourceError('Bu dosya türü yüklenemez: $name (PDF, .docx, .txt ya da .md olmalı).');
      final file = File(path);
      final size = await file.length();
      if (size > maxSourceBytes) throw SourceError('Dosya çok büyük: $name (${sourceSizeText(size)}; en çok 100 MB).');
      if (size == 0) throw SourceError('Dosya boş: $name');
      _set('Gemini deposuna bakılıyor…');
      final store = await _store(targetSection, k, create: true);
      for (final old in await api.documents(store, k)) {
        if (old.title == name) {
          _set('eski kopya siliniyor: $name');
          await api.deleteDocument(old.id, k);
        }
      }
      _set('yükleniyor: $name (${sourceSizeText(size)})');
      final (op, done, error) = await api.upload(await file.readAsBytes(), mime, name, store, k);
      var failure = error;
      if (failure.isEmpty && !done) {
        _set('Google işliyor: $name');
        failure = await api.waitOperation(op, k, Duration(seconds: 90 + (size / 1e6 * 8).ceil()), pause: operationPause) ?? '';
      }
      docs[targetSection] = await api.documents(store, k);
      if (failure.isNotEmpty) throw SourceError('Google dosyayı işleyemedi: $name ($failure)');
      return true;
    });
    return ok ?? false;
  }

  /// Belgeyi depodan siler.
  Future<void> remove(SourceDoc doc, int fromSection) => _guard<void>((k) async {
        _set('depodan siliniyor: ${doc.title}');
        await api.deleteDocument(doc.id, k);
        final store = await _store(fromSection, k, create: false);
        docs[fromSection] = store.isEmpty ? const [] : await api.documents(store, k);
      });

  /// Yükleme işleminin durumunu sorma aralığı (sınamada kısaltılır).
  Duration operationPause = const Duration(seconds: 3);
}
