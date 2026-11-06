import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../camera/camera_source.dart';
import '../rag/answerer.dart' show AnswerLength;

/// Kullanıcının cihaz ve kullanım seçimleri (telefonda kalıcı).
class SettingsStore extends ChangeNotifier {
  SettingsStore._(this._p);

  final SharedPreferences _p;

  static Future<SettingsStore> load() async =>
      SettingsStore._(await SharedPreferences.getInstance());

  // ----------------------------------------------------------- mikrofon

  /// Seçili mikrofonun kimliği; null = telefonun kendi mikrofonu.
  String? get micId => _p.getString('micId');
  String? get micLabel => _p.getString('micLabel');

  Future<void> setMic(String? id, String? label) async {
    if (id == null) {
      await _p.remove('micId');
      await _p.remove('micLabel');
    } else {
      await _p.setString('micId', id);
      await _p.setString('micLabel', label ?? id);
    }
    notifyListeners();
  }

  // ----------------------------------------------------------- ses çıkışı

  /// Seçili çıkışın anahtarı ("tür|ad"); null = otomatik.
  String? get outputKey => _p.getString('outputKey');
  String? get outputLabel => _p.getString('outputLabel');

  Future<void> setOutput(String? key, String? label) async {
    if (key == null) {
      await _p.remove('outputKey');
      await _p.remove('outputLabel');
    } else {
      await _p.setString('outputKey', key);
      await _p.setString('outputLabel', label ?? key);
    }
    notifyListeners();
  }

  /// Okuma hızı: 1.0 normal, 0.7 yavaş, 1.4 hızlı.
  double get speechSpeed => _p.getDouble('speechSpeed') ?? 1.0;
  Future<void> setSpeechSpeed(double v) async {
    await _p.setDouble('speechSpeed', v);
    notifyListeners();
  }

  /// Konuşma tanıma dili: 'tr' (Türkçe), 'en' (İngilizce) ya da '' (otomatik).
  String get speechLanguage => _p.getString('speechLanguage') ?? 'tr';
  Future<void> setSpeechLanguage(String v) async {
    await _p.setString('speechLanguage', v);
    notifyListeners();
  }

  /// Cevap gelince otomatik sesli oku.
  bool get autoSpeak => _p.getBool('autoSpeak') ?? true;
  Future<void> setAutoSpeak(bool v) async {
    await _p.setBool('autoSpeak', v);
    notifyListeners();
  }

  // ----------------------------------------------------------- yapay zeka

  /// Yapay zeka dokümana dayanarak açıklasın (kapalıysa yalnızca alıntı).
  bool get aiAnswers => _p.getBool('aiAnswers') ?? true;
  Future<void> setAiAnswers(bool v) async {
    await _p.setBool('aiAnswers', v);
    notifyListeners();
  }

  /// Aramada kullanılmayan (kapatılmış) hazır kütüphanelerin kimlikleri.
  List<String> get disabledLibraries => _p.getStringList('disabledLibraries') ?? const [];
  Future<void> setLibraryEnabled(String id, bool enabled) async {
    final list = [...disabledLibraries]..remove(id);
    if (!enabled) list.add(id);
    await _p.setStringList('disabledLibraries', list);
    notifyListeners();
  }

  /// Dokümanda yoksa genel bilgiyle (etiketli) cevaplasın.
  bool get generalKnowledge => _p.getBool('generalKnowledge') ?? true;
  Future<void> setGeneralKnowledge(bool v) async {
    await _p.setBool('generalKnowledge', v);
    notifyListeners();
  }

  AnswerLength get answerLength {
    final name = _p.getString('answerLength');
    return AnswerLength.values.where((l) => l.name == name).firstOrNull ?? AnswerLength.normal;
  }

  Future<void> setAnswerLength(AnswerLength v) async {
    await _p.setString('answerLength', v.name);
    notifyListeners();
  }

  /// Soru çözerken derin düşünme: model cevaptan önce düşünür (daha doğru,
  /// ama telefonda 2-4 kat daha yavaş).
  bool get deepThinking => _p.getBool('deepThinking') ?? false;
  Future<void> setDeepThinking(bool v) async {
    await _p.setBool('deepThinking', v);
    notifyListeners();
  }

  /// Çözüm kipi: 'otomatik' (kelime/dil bilgisi/paragraf hızlı, sayısal ve mantık tam), 'hizli', 'tam'.
  /// null: kurulu modele göre (küçük modelde hızlı, büyükte otomatik).
  String? get solveMode => _p.getString('solveMode');
  Future<void> setSolveMode(String v) async {
    await _p.setString('solveMode', v);
    notifyListeners();
  }

  // ---- çevrimiçi yardım (isteğe bağlı; internet yoksa kullanılmaz)

  /// 'kapali', 'emin_degil' (yalnızca emin olmadığında), 'her_soru'.
  String get onlineMode => _p.getString('onlineMode') ?? 'emin_degil';
  Future<void> setOnlineMode(String v) async {
    await _p.setString('onlineMode', v);
    notifyListeners();
  }

  /// 'gemini', 'groq', 'openrouter', 'ozel'.
  String get onlineProvider => _p.getString('onlineProvider') ?? 'gemini';
  String get onlineUrl => _p.getString('onlineUrl') ?? '';
  String get onlineModel => _p.getString('onlineModel') ?? '';
  String get onlineKey => _p.getString('onlineKey') ?? '';
  Future<void> setOnline({String? provider, String? url, String? model, String? key}) async {
    if (provider != null) await _p.setString('onlineProvider', provider);
    if (url != null) await _p.setString('onlineUrl', url);
    if (model != null) await _p.setString('onlineModel', model);
    if (key != null) await _p.setString('onlineKey', key.trim());
    notifyListeners();
  }

  /// Anahtarsız web (DuckDuckGo) ve Vikipedi araması.
  bool get webSearch => _p.getBool('webSearch') ?? true;
  Future<void> setWebSearch(bool v) async {
    await _p.setBool('webSearch', v);
    notifyListeners();
  }

  /// Çevrimiçi modelden gelen (doğrulanmış) cevaplar eğitim verisine de katılsın.
  bool get onlineToTraining => _p.getBool('onlineToTraining') ?? true;
  Future<void> setOnlineToTraining(bool v) async {
    await _p.setBool('onlineToTraining', v);
    notifyListeners();
  }

  /// Yedek için bütün ayarlar (anahtar hariç).
  Map<String, Object?> exportAll() => {
        for (final k in _p.getKeys())
          if (k != 'onlineKey') k: _p.get(k),
      };

  Future<void> importAll(Map<String, Object?> m) async {
    for (final e in m.entries) {
      final v = e.value;
      if (v is bool) {
        await _p.setBool(e.key, v);
      } else if (v is int) {
        await _p.setInt(e.key, v);
      } else if (v is double) {
        await _p.setDouble(e.key, v);
      } else if (v is String) {
        await _p.setString(e.key, v);
      } else if (v is List) {
        await _p.setStringList(e.key, v.map((x) => '$x').toList());
      }
    }
    notifyListeners();
  }

  /// Telefonun kendi sesiyle oku (Android; Samsung'un Türkçe sesi daha doğal). Kapalıysa uygulamanın sesi.
  bool get systemVoice => _p.getBool('systemVoice') ?? true;
  Future<void> setSystemVoice(bool v) async {
    await _p.setBool('systemVoice', v);
    notifyListeners();
  }

  /// Hızlı çözüm: test sorularını kısa bağlamla (konu notu, çözümlü örnek ve ikinci
  /// tur olmadan) çözer. null: kurulu modele göre (küçük modelde açık, büyükte kapalı).
  bool? get fastSolve => _p.getBool('fastSolve');
  Future<void> setFastSolve(bool v) async {
    await _p.setBool('fastSolve', v);
    notifyListeners();
  }

  /// Söz kesme: sohbet modunda asistan konuşurken kullanıcı araya girerse
  /// okuma durur ve dinlenir ("devam et" denirse kaldığı yerden sürer).
  bool get bargeIn => _p.getBool('bargeIn') ?? true;
  Future<void> setBargeIn(bool v) async {
    await _p.setBool('bargeIn', v);
    notifyListeners();
  }

  /// Sohbet modu: cevap okunduktan sonra kendiliğinden yeniden dinle.
  bool get conversationMode => _p.getBool('conversationMode') ?? false;
  Future<void> setConversationMode(bool v) async {
    await _p.setBool('conversationMode', v);
    notifyListeners();
  }

  // ----------------------------------------------------------- kamera

  CameraSourceConfig get camera {
    final raw = _p.getString('camera');
    if (raw == null) return const CameraSourceConfig(kind: CameraKind.dahili);
    try {
      return CameraSourceConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const CameraSourceConfig(kind: CameraKind.dahili);
    }
  }

  Future<void> setCamera(CameraSourceConfig c) async {
    await _p.setString('camera', jsonEncode(c.toJson()));
    notifyListeners();
  }
}
