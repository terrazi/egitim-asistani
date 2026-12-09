import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../camera/camera_source.dart';
import '../rag/answerer.dart' show AnswerLength;
import '../core/exam_timer.dart';
import '../rag/cloud_engines.dart';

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

  // ----------------------------------------------------------- bulut (online beyin)

  /// Varsayılan Modal 'sor' adresi (kullanıcı ayarlardan değiştirebilir).
  static const defaultCloudUrl = 'https://terrazi--tutor-rag-sor.us-east.modal.run';

  /// İnternet varken güçlü bulut modeli (Modal RAG) kullanılsın.
  /// Kapalıysa ya da internet yoksa cihaz-içi model devreye girer.
  bool get cloudEnabled => _p.getBool('cloudEnabled') ?? true;
  Future<void> setCloudEnabled(bool v) async {
    await _p.setBool('cloudEnabled', v);
    notifyListeners();
  }

  /// Bulut beyninin adresi.
  String get cloudUrl => _p.getString('cloudUrl') ?? defaultCloudUrl;
  Future<void> setCloudUrl(String v) async {
    final t = v.trim();
    if (t.isEmpty) {
      await _p.remove('cloudUrl');
    } else {
      await _p.setString('cloudUrl', t);
    }
    notifyListeners();
  }

  /// Kullanım biçimi: 'sesli' (konuş-dinle), 'goruntulu' (kamera/yazı),
  /// 'hibrit' (hepsi). Arayüz buna göre öne çıkar.
  String get interactionMode => _p.getString('interactionMode') ?? 'hibrit';
  Future<void> setInteractionMode(String v) async {
    await _p.setString('interactionMode', v);
    notifyListeners();
  }

  /// Öğrenme modunda: cevap verilince açıklama kendiliğinden gelsin
  /// (her seferinde "Açıkla"ya basmaya gerek kalmaz).
  bool get autoExplain => _p.getBool('autoExplain') ?? false;
  Future<void> setAutoExplain(bool v) async {
    await _p.setBool('autoExplain', v);
    notifyListeners();
  }

  // ----------------------------------------------------------- yapay zeka firmaları (çoklu)

  EngineConfig? _engines;

  /// Firmalar (Gemini, Claude, ChatGPT, Modal), anahtarları, model yuvaları ve
  /// Sınav bölümündeki yarış davranışı.
  EngineConfig get engines => _engines ??= EngineConfig.decode(_p.getString('engines'));
  Future<void> setEngines(EngineConfig v) async {
    _engines = v;
    await _p.setString('engines', v.encode());
    notifyListeners();
  }

  // ----------------------------------------------------------- sınav zamanlayıcısı

  /// Her gün belirlenen saatte Sınav modülü doğrudan açılsın.
  bool get examTimerEnabled => _p.getBool('examTimerEnabled') ?? false;
  Future<void> setExamTimerEnabled(bool v) async {
    await _p.setBool('examTimerEnabled', v);
    if (v) await _skipTodayIfPassed();
    notifyListeners();
  }

  /// Zamanlayıcı açılırken ya da saati değişirken: seçilen saat bugün geçtiyse ilk
  /// açılış yarındır (ayar yapılır yapılmaz Sınav açılmasın); geçmediyse bugün açılır.
  Future<void> _skipTodayIfPassed() async {
    final now = DateTime.now();
    final m = examTimerMinutes;
    final at = DateTime(now.year, now.month, now.day, m ~/ 60, m % 60);
    if (at.isAfter(now)) {
      await _p.remove('examTimerFired');
    } else {
      await _p.setString('examTimerFired', ExamTimer.dayKey(now));
    }
  }

  /// Zamanlayıcının saati: gece yarısından itibaren dakika (varsayılan 09:00).
  int get examTimerMinutes => _p.getInt('examTimerMinutes') ?? 9 * 60;
  Future<void> setExamTimerMinutes(int v) async {
    await _p.setInt('examTimerMinutes', v < 0 ? 0 : (v > 1439 ? 1439 : v));
    await _skipTodayIfPassed();
    notifyListeners();
  }

  /// Zamanlayıcının en son tetiklendiği gün (yyyy-aa-gg); aynı gün iki kez açmaz.
  String? get examTimerFired => _p.getString('examTimerFired');
  Future<void> setExamTimerFired(String day) async {
    await _p.setString('examTimerFired', day);
  }

  // ----------------------------------------------------------- öğrenme ilerlemesi

  /// Öğrenme modunun ilerleme kaydı (LearnProgress.encode biçiminde).
  String? get learnProgress => _p.getString('learnProgress');
  Future<void> setLearnProgress(String v) async {
    await _p.setString('learnProgress', v);
  }

  /// Seri okuma: kamera açıkken yeni soru sabitlenince kendiliğinden okunur ve sorulur;
  /// cevap okununca kamera yeniden açılır (kullanıcı kameradan çıkana kadar).
  bool get serialCamera => _p.getBool('serialCamera') ?? true;
  Future<void> setSerialCamera(bool v) async {
    await _p.setBool('serialCamera', v);
  }

  /// Kullanıcının dosyadan (PDF, Word, metin) yüklediği sorular: her satır bir
  /// soru (sorular.jsonl biçimi; bkz. rag/question_import.dart).
  String get userQuestions => _p.getString('userQuestions') ?? '';
  Future<void> setUserQuestions(String v) async {
    await _p.setString('userQuestions', v);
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
