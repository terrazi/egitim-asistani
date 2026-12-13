import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../camera/camera_source.dart';
import '../core/system_channel.dart';
import '../rag/answerer.dart' show AnswerLength;
import '../core/exam_timer.dart';
import '../rag/cloud_engines.dart';
import '../rag/local_mode.dart' show localModes, localDefaultMode;
import '../sinav/shortcuts.dart' show shortcutPresets;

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

  /// Sınav bölümünde ses yalnız kulaklıktan (kablolu, USB, Bluetooth) çıkar; telefonun hoparlörü
  /// kullanılmaz, kulaklık yoksa ya da koparsa program susar (eski Sesli Kontrol'ün kuralı; varsayılan açık).
  bool get examHeadphonesOnly => _p.getBool('examHeadphonesOnly') ?? true;
  Future<void> setExamHeadphonesOnly(bool v) async {
    await _p.setBool('examHeadphonesOnly', v);
    notifyListeners();
  }

  /// Eğitim bölümünde ses yalnız kulaklıktan çıkar (eski Eğitim Asistanı hoparlörü de kullanırdı; varsayılan kapalı).
  bool get tutorHeadphonesOnly => _p.getBool('tutorHeadphonesOnly') ?? false;
  Future<void> setTutorHeadphonesOnly(bool v) async {
    await _p.setBool('tutorHeadphonesOnly', v);
    notifyListeners();
  }

  /// Okuma hızı: 1.0 normal, 0.7 yavaş, 1.4 hızlı.
  double get speechSpeed => _p.getDouble('speechSpeed') ?? 1.0;
  Future<void> setSpeechSpeed(double v) async {
    await _p.setDouble('speechSpeed', v);
    notifyListeners();
  }

  /// Konuşma tanıma dili: 'tr' (Türkçe), 'en' (İngilizce) ya da '' (otomatik).
  /// Programın konuşma sesi (yüzde 20–100). Sesle de değişir: "sesi aç", "sesi kıs", "sesi yüzde elli yap".
  int get speechVolume => (_p.getInt('speechVolume') ?? 100).clamp(20, 100).toInt();
  Future<void> setSpeechVolume(int v) async {
    await _p.setInt('speechVolume', v.clamp(20, 100).toInt());
    notifyListeners();
  }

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

  /// Yalnız emin olduklarını cevapla (yerel yapay zeka): test sorusu şıklar kaydırılarak [localSureRuns] kez çözülür; en az
  /// [localSureAgree] çözümde aynı şık çıkmazsa soru bırakılır ("Emin değilim").
  bool get localSureOnly => _p.getBool('localSureOnly') ?? false;
  Future<void> setLocalSureOnly(bool v) async {
    await _p.setBool('localSureOnly', v);
    notifyListeners();
  }

  int get localSureRuns => _p.getInt('localSureRuns') ?? 3;
  int get localSureAgree => _p.getInt('localSureAgree') ?? 3;
  Future<void> setLocalSure(int runs, int agree) async {
    final r = runs.clamp(2, 7).toInt();
    await _p.setInt('localSureRuns', r);
    await _p.setInt('localSureAgree', agree.clamp(1, r).toInt());
    notifyListeners();
  }

  /// Son "Yerel yapay zekayı sına" sonucu (ayarlarda gösterilir).
  String get localTestSummary => _p.getString('localTestSummary') ?? '';
  Future<void> setLocalTestSummary(String v) async {
    await _p.setString('localTestSummary', v);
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

  // ----------------------------------------------------------- koruma (eski Sesli Kontrol'deki gibi)

  /// Kapanma engeli: program yalnız "Programı kapat" düğmesiyle kapanır (geri tuşu çıkmaz;
  /// başka yolla kapanırsa telefonun otomasyonu yeniden açar).
  bool get closeGuard => _p.getBool('closeGuard') ?? true;
  Future<void> setCloseGuard(bool v) async {
    await _p.setBool('closeGuard', v);
  }

  /// Program kapanınca yeniden açılsın mı (iPhone'daki "Yeniden açılsın mı" eylemi bunu okur):
  /// program öne gelince true, "Programı kapat" ile kapatılınca false.
  bool get reopenAllowed => _p.getBool('reopenAllowed') ?? false;
  Future<void> setReopenAllowed(bool v, {String reason = ''}) async {
    await _p.setBool('reopenAllowed', v);
    // nedeni "Yeniden açılsın mı" eylemi günlüğe yazar (eski Sesli Kontrol'deki gibi)
    final block = v ? '' : (reason.isEmpty ? 'program bilerek kapatıldı' : reason);
    await _p.setString('reopenBlock', block);
    // iPhone'daki eylem bayrağı doğrudan UserDefaults'tan okur (eski Sesli Kontrol'deki gibi)
    await SystemChannel.reopenBlock(block);
  }

  /// Yeniden açılmama nedeni (boş: açılabilir).
  String get reopenBlock => _p.getString('reopenBlock') ?? '';

  /// Ekran kilitliyken ekranı karart (pil ve dikkat dağılmaması için).
  /// Canlı ön izlemeyi kapat: kamera görüntüsü ekrana çizilmez (pil tasarrufu; özellikle pili zayıf telefonlarda). Tarama ve çekim aynen çalışır.
  bool get examPreviewOff => _p.getBool('examPreviewOff') ?? false;
  Future<void> setExamPreviewOff(bool v) async {
    await _p.setBool('examPreviewOff', v);
    notifyListeners();
  }

  bool get dimOnLock => _p.getBool('dimOnLock') ?? true;
  Future<void> setDimOnLock(bool v) async {
    await _p.setBool('dimOnLock', v);
  }

  // ----------------------------------------------------------- Sınav (tarama) ayarları
  // Varsayılanlar ve sınırlar Windows programıyla aynıdır.

  /// Bir taramanın süresi (sn; 10–300).
  int get examScanSeconds => (_p.getInt('examScanSeconds') ?? 60).clamp(10, 300).toInt();
  Future<void> setExamScanSeconds(int v) async {
    await _p.setInt('examScanSeconds', v.clamp(10, 300).toInt());
  }

  /// Saniyede seçilen kare (1–4).
  int get examScanRate => (_p.getInt('examScanRate') ?? 2).clamp(1, 4).toInt();
  Future<void> setExamScanRate(int v) async {
    await _p.setInt('examScanRate', v.clamp(1, 4).toInt());
  }

  /// Yapay zekaya saniyede en çok giden kare (1 ya da 2); kamera hızlı kaydıysa ikinci kare de gider.
  int get examSentPerSecond => (_p.getInt('examSentPerSecond') ?? 1).clamp(1, 2).toInt();
  Future<void> setExamSentPerSecond(int v) async {
    await _p.setInt('examSentPerSecond', v.clamp(1, 2).toInt());
  }

  /// Benzer ve bulanık kareleri azalt.
  bool get examThinFrames => _p.getBool('examThinFrames') ?? true;
  Future<void> setExamThinFrames(bool v) async {
    await _p.setBool('examThinFrames', v);
  }

  /// Cevapları sesli oku.
  /// "Soruyu çek": tek soru çekiminin süresi (sn).
  int get examCaptureSeconds => (_p.getInt('examCaptureSeconds') ?? 10).clamp(3, 30).toInt();
  Future<void> setExamCaptureSeconds(int v) => _setInt('examCaptureSeconds', v.clamp(3, 30).toInt());

  /// Sesle okunan soruda ses kaydını da gönder (yalnız tek firma Gemini seçiliyken; asıl kaynak odur).
  bool get examDictationAudio => _p.getBool('examDictationAudio') ?? true;
  Future<void> setExamDictationAudio(bool v) => _setBool('examDictationAudio', v);

  /// Soru okunurken bu kadar saniye sessizlik olursa okuma bitmiş sayılır ("Cevapla" denmese de).
  int get examDictationSilence => (_p.getInt('examDictationSilence') ?? 15).clamp(3, 60).toInt();
  Future<void> setExamDictationSilence(int v) => _setInt('examDictationSilence', v.clamp(3, 60).toInt());

  /// İsteğe çözüm kurallarını da ekle (eski "Çözüm kurallarını gönder"; varsayılan açık).
  bool get examSolveRules => _p.getBool('examSolveRules') ?? true;
  Future<void> setExamSolveRules(bool v) => _setBool('examSolveRules', v);

  /// Tek firma sırasında en son cevap veren model ("ad|model"): sıradaki istekte ilk o denenir (eski lastAnsweredModel).
  String get examLastAnswered => _p.getString('examLastAnswered') ?? '';
  Future<void> setExamLastAnswered(String v) => _p.setString('examLastAnswered', v);

  /// Sınav sürerken internet kopunca hemen söyle, dönünce haber ver (eski "Anında tespit"; varsayılan açık).
  bool get examInstantDetection => _p.getBool('examInstantDetection') ?? true;
  Future<void> setExamInstantDetection(bool v) => _setBool('examInstantDetection', v);

  /// Kameraya ulaşılamıyorsa kaç dakikada bir bakılıp söylensin (eski cameraCheckMinutes; 1–60, varsayılan 5).
  int get examCameraCheckMinutes => (_p.getInt('examCameraCheckMinutes') ?? 5).clamp(1, 60).toInt();
  Future<void> setExamCameraCheckMinutes(int v) => _setInt('examCameraCheckMinutes', v.clamp(1, 60).toInt());

  /// Cevapları Gemini sesiyle oku (Gemini anahtarı varsa; kısa anonslar telefonun sesiyle; eski geminiVoice; varsayılan açık).
  bool get examGeminiVoice => _p.getBool('examGeminiVoice') ?? true;
  Future<void> setExamGeminiVoice(bool v) => _setBool('examGeminiVoice', v);

  /// Okunan soruda numara yoksa numara sorulur (eski askMissingNumber; varsayılan açık).
  bool get examAskMissingNumber => _p.getBool('examAskMissingNumber') ?? true;
  Future<void> setExamAskMissingNumber(bool v) => _setBool('examAskMissingNumber', v);

  /// Sesle okunan sorunun cevabından sonra "Lütfen sonraki soruyu okuyun" denir ve dinlenir (eski askNextQuestion; varsayılan açık).
  bool get examAskNextQuestion => _p.getBool('examAskNextQuestion') ?? true;
  Future<void> setExamAskNextQuestion(bool v) => _setBool('examAskNextQuestion', v);

  /// Okuma yarıda kesilirse en son okunan cümle söylenir, oradan devam edilir (eski smartResume; varsayılan açık).
  bool get examSmartResume => _p.getBool('examSmartResume') ?? true;
  Future<void> setExamSmartResume(bool v) => _setBool('examSmartResume', v);

  /// Okunan soru İngilizce tanıyıcıdan da geçer (eski englishDictation; varsayılan açık).
  bool get examEnglishDictation => _p.getBool('examEnglishDictation') ?? true;
  Future<void> setExamEnglishDictation(bool v) => _setBool('examEnglishDictation', v);

  /// Taramada süre anonsu (10 sn'de bir) ve 30 sn'lik sayfa denetimi; kapalıyken kalan süre 30 ve 10 sn'de söylenir.
  /// Tek soru çekiminden önce sesle konumlandırma: kadraj sesle tarif edilir, uygun olunca çekim başlar.
  bool get examGuidance => _p.getBool('examGuidance') ?? false;
  Future<void> setExamGuidance(bool v) => _setBool('examGuidance', v);

  bool get examSeriesGuidance => _p.getBool('examSeriesGuidance') ?? false;
  Future<void> setExamSeriesGuidance(bool v) => _setBool('examSeriesGuidance', v);

  // ---- sesle konumlandırmanın ayrıntıları (eski iPhone Sesli Kontrol: Ayarlar > Sesle konumlandırma; Windows ile aynı varsayılanlar)
  /// Konumlandırma ve çekim cümleleri sesli söylenir (kapalıyken konumlandırma sessiz çalışır).
  bool get examGuidanceVoice => _p.getBool('examGuidanceVoice') ?? true;
  Future<void> setExamGuidanceVoice(bool v) => _setBool('examGuidanceVoice', v);

  /// Kamera ve gönderim durumu haberleri de söylenir (kamera pili, görüntü kesildi…).
  bool get examStatusNotices => _p.getBool('examStatusNotices') ?? true;
  Future<void> setExamStatusNotices(bool v) => _setBool('examStatusNotices', v);

  /// Netlik isteği: 0 düşük, 1 orta, 2 yüksek.
  int get examGuidanceSharpness => (_p.getInt('examGuidanceSharpness') ?? 1).clamp(0, 2).toInt();
  Future<void> setExamGuidanceSharpness(int v) => _setInt('examGuidanceSharpness', v.clamp(0, 2).toInt());

  bool get examGuidanceGlare => _p.getBool('examGuidanceGlare') ?? true;
  Future<void> setExamGuidanceGlare(bool v) => _setBool('examGuidanceGlare', v);

  bool get examGuidanceDescribe => _p.getBool('examGuidanceDescribe') ?? true;
  Future<void> setExamGuidanceDescribe(bool v) => _setBool('examGuidanceDescribe', v);

  bool get examGuidancePageEdges => _p.getBool('examGuidancePageEdges') ?? true;
  Future<void> setExamGuidancePageEdges(bool v) => _setBool('examGuidancePageEdges', v);

  /// Tek soru çekiminde saniyeleri sesli say.
  bool get examCountdown => _p.getBool('examCountdown') ?? false;
  Future<void> setExamCountdown(bool v) => _setBool('examCountdown', v);

  /// Taramada kamera hareketini izle (hızlı kaydırma / az gezdirme uyarısı).
  bool get examMotionTracking => _p.getBool('examMotionTracking') ?? true;
  Future<void> setExamMotionTracking(bool v) => _setBool('examMotionTracking', v);

  /// Taramada yazı tanıma daha sık (saniyede iki kez) çalışır.
  bool get examAccurateReading => _p.getBool('examAccurateReading') ?? true;
  Future<void> setExamAccurateReading(bool v) => _setBool('examAccurateReading', v);

  /// Tek soru çekiminde saniyede iki karelik kısa video da Gemini'ye gider (eski videoToGemini; varsayılan açık).
  bool get examVideoToGemini => _p.getBool('examVideoToGemini') ?? true;
  Future<void> setExamVideoToGemini(bool v) => _setBool('examVideoToGemini', v);

  /// Gemini'de 3 MB'tan büyük görüntüler PDF olarak dosya yüklenir (eski largeUpload; varsayılan açık).
  /// Kestirme adları (iPhone; eski PresetShortcut). Yazılmamışsa hazır ad; boş bırakılan adım kapalıdır.
  String shortcutName(String step) => (_p.getString('shortcut_$step') ?? shortcutPresets[step] ?? '').trim();
  Future<void> setShortcutName(String step, String name) async {
    await _p.setString('shortcut_$step', name);
    notifyListeners();
  }

  /// Bağlantılar hep açık (eski stayOnWifi, varsayılan açık): telefon kameranın Wi-Fi'sinde kalır, internet hücreselden gelir;
  /// kestirmeler yalnız kopan bağlantıyı onarır. Kapalıyken eski düzen: her çekimde "Kameraya Geç", sonra "Hücresel Veri".
  bool get examStayOnWifi => _p.getBool('examStayOnWifi') ?? true;
  Future<void> setExamStayOnWifi(bool v) => _setBool('examStayOnWifi', v);

  /// Açıkken Sınav ekranında "Son fotoğraf" gösterilmez (eski: lastShotOff).
  bool get examLastShotOff => _p.getBool('examLastShotOff') ?? false;
  Future<void> setExamLastShotOff(bool v) => _setBool('examLastShotOff', v);
  bool get examLargeUpload => _p.getBool('examLargeUpload') ?? true;
  Future<void> setExamLargeUpload(bool v) => _setBool('examLargeUpload', v);

  // ---- görüntü (eski iPhone Sesli Kontrol: Ayarlar > Görüntü)
  static const List<String> imageOrientations = ['normal', 'right90', 'left90', 'rotate180'];

  /// Kadraj ile görüntü yönü uyumlu olmalı: dikey kadrajda 90° sağa / sola, yatayda normal / 180°.
  static String frameOrientation(String orientation, int frame) {
    final quarter = orientation == 'right90' || orientation == 'left90';
    if (frame == 1) return quarter ? orientation : 'right90';
    return quarter ? 'normal' : orientation;
  }

  String get examImageOrientation {
    final v = _p.getString('examImageOrientation') ?? 'normal';
    return imageOrientations.contains(v) ? v : 'normal';
  }

  Future<void> setExamImageOrientation(String v) async {
    if (!imageOrientations.contains(v)) return;
    await _p.setString('examImageOrientation', v);
    await _p.setInt('examGuidanceFrame', v == 'right90' || v == 'left90' ? 1 : 0);
    notifyListeners();
  }

  /// Kadraj: 0 yatay, 1 dikey.
  int get examGuidanceFrame => (_p.getInt('examGuidanceFrame') ?? 0).clamp(0, 1).toInt();
  Future<void> setExamGuidanceFrame(int v) async {
    final f = v.clamp(0, 1).toInt();
    await _p.setInt('examGuidanceFrame', f);
    await _p.setString('examImageOrientation', frameOrientation(examImageOrientation, f));
    notifyListeners();
  }

  bool get examAutoOrientation => _p.getBool('examAutoOrientation') ?? false;
  Future<void> setExamAutoOrientation(bool v) => _setBool('examAutoOrientation', v);

  /// Fotoğraf iyileştirme: 0 kapalı, 1 hafif, 2 güçlü.
  int get examEnhancement => (_p.getInt('examEnhancement') ?? 1).clamp(0, 2).toInt();
  Future<void> setExamEnhancement(int v) => _setInt('examEnhancement', v.clamp(0, 2).toInt());

  bool get examDeskew => _p.getBool('examDeskew') ?? false;
  Future<void> setExamDeskew(bool v) => _setBool('examDeskew', v);

  /// Büyütme: 1, 1,5 ya da 2 kat.
  double get examUpscale {
    final v = _p.getDouble('examUpscale') ?? 1.0;
    return [1.0, 1.5, 2.0].reduce((a, b) => (a - v).abs() <= (b - v).abs() ? a : b);
  }

  Future<void> setExamUpscale(double v) async {
    await _p.setDouble('examUpscale', [1.0, 1.5, 2.0].reduce((a, b) => (a - v).abs() <= (b - v).abs() ? a : b));
    notifyListeners();
  }

  /// Kameranın saat yazısı: blur (bulanık) | crop (kes) | keep (bırak).
  String get examTimestampMode {
    final v = _p.getString('examTimestampMode') ?? 'blur';
    return const ['blur', 'crop', 'keep'].contains(v) ? v : 'blur';
  }

  Future<void> setExamTimestampMode(String v) async {
    if (!const ['blur', 'crop', 'keep'].contains(v)) return;
    await _p.setString('examTimestampMode', v);
    notifyListeners();
  }

  /// İyileştirilen fotoğrafın JPEG kalitesi (0,5–0,95).
  double get examJpegQuality => (_p.getDouble('examJpegQuality') ?? 0.92).clamp(0.5, 0.95).toDouble();
  Future<void> setExamJpegQuality(double v) async {
    await _p.setDouble('examJpegQuality', v.clamp(0.5, 0.95).toDouble());
    notifyListeners();
  }

  // ---- otomatik tarama (eski iPhone Sesli Kontrol: otomatik zamanlı başlatma)

  /// Kamera açılış saati kullan / saat (gün içi dakika).
  bool get examAutoOpenEnabled => _p.getBool('examAutoOpenEnabled') ?? false;
  Future<void> setExamAutoOpenEnabled(bool v) => _setBool('examAutoOpenEnabled', v);
  int get examAutoOpenMinutes => (_p.getInt('examAutoOpenMinutes') ?? 9 * 60).clamp(0, 1439).toInt();
  Future<void> setExamAutoOpenMinutes(int v) => _setInt('examAutoOpenMinutes', v.clamp(0, 1439).toInt());

  /// En geç başlama saati kullan: soru okutulmasa da o saatte geri sayımla başlanır.
  bool get examAutoLatestEnabled => _p.getBool('examAutoLatestEnabled') ?? false;
  Future<void> setExamAutoLatestEnabled(bool v) => _setBool('examAutoLatestEnabled', v);
  int get examAutoLatestMinutes => (_p.getInt('examAutoLatestMinutes') ?? 9 * 60 + 10).clamp(0, 1439).toInt();
  Future<void> setExamAutoLatestMinutes(int v) => _setInt('examAutoLatestMinutes', v.clamp(0, 1439).toInt());

  /// Başlangıç sorusu ve sınavın soru sayısı (0: belirtilmedi; ulaşılınca cevaplar baştan okunur ve sınav tamamlanır).
  int get examAutoFirstNumber => (_p.getInt('examAutoFirstNumber') ?? 1).clamp(1, 300).toInt();
  Future<void> setExamAutoFirstNumber(int v) => _setInt('examAutoFirstNumber', v.clamp(1, 300).toInt());
  int get examAutoQuestionCount => (_p.getInt('examAutoQuestionCount') ?? 0).clamp(0, 300).toInt();
  Future<void> setExamAutoQuestionCount(int v) => _setInt('examAutoQuestionCount', v.clamp(0, 300).toInt());

  Future<void> _setInt(String key, int v) async {
    await _p.setInt(key, v);
    notifyListeners();
  }

  // ---- okuma komutları ve bölümler (eski iPhone Sesli Kontrol'deki seçenekler; üç sürümde aynı)

  /// "Testi bitir" onaylanınca cevaplar (numara ve şık) okunur, sonra Devam / Tekrar / Bitir sorulur.
  bool get examReadAtEnd => _p.getBool('examReadAtEnd') ?? true;
  Future<void> setExamReadAtEnd(bool v) => _setBool('examReadAtEnd', v);

  /// Yapay zekaya gönderilince "… gönderildi, cevap bekleniyor", uzarsa 15 sn'de bir "Cevap bekleniyor".
  bool get examSpokenProgress => _p.getBool('examSpokenProgress') ?? true;
  Future<void> setExamSpokenProgress(bool v) => _setBool('examSpokenProgress', v);

  /// Program sessiz bir işle meşgulken kısa bilgi verir.
  bool get examGapNarration => _p.getBool('examGapNarration') ?? true;
  Future<void> setExamGapNarration(bool v) => _setBool('examGapNarration', v);

  int get examGapNarrationSeconds => (_p.getInt('examGapNarrationSeconds') ?? 10).clamp(5, 30).toInt();
  Future<void> setExamGapNarrationSeconds(int v) async {
    await _p.setInt('examGapNarrationSeconds', v.clamp(5, 30).toInt());
    notifyListeners();
  }

  /// Ekrana yazılan uyarılar sesli de söylenir.
  bool get examSpokenWarnings => _p.getBool('examSpokenWarnings') ?? true;
  Future<void> setExamSpokenWarnings(bool v) => _setBool('examSpokenWarnings', v);

  /// "Cevapları tekrarla" / "Testi bitir" okumasında cevaplar arası boşluk (sn).
  int get examReplayGap => (_p.getInt('examReplayGap') ?? 3).clamp(0, 10).toInt();
  Future<void> setExamReplayGap(int v) async {
    await _p.setInt('examReplayGap', v.clamp(0, 10).toInt());
    notifyListeners();
  }

  /// Sınav bölümleri: [index] 0…3. Açık bölümler sırayla çalışır; soru sayısı 0 ise sınır 100'dür.
  bool examSectionOn(int index) => _p.getBool('examSection${index + 1}On') ?? false;
  Future<void> setExamSectionOn(int index, bool v) => _setBool('examSection${index + 1}On', v);
  int examSectionCount(int index) => (_p.getInt('examSection${index + 1}Count') ?? 0).clamp(0, 100).toInt();
  Future<void> setExamSectionCount(int index, int v) async {
    await _p.setInt('examSection${index + 1}Count', v.clamp(0, 100).toInt());
    notifyListeners();
  }

  /// Etkin bölümlerin soru sayıları (yeni başlayan sınava uygulanır).
  List<int> get examSectionPlan => [for (var i = 0; i < 4; i++) if (examSectionOn(i)) examSectionCount(i)];

  Future<void> _setBool(String key, bool v) async {
    await _p.setBool(key, v);
    notifyListeners();
  }

  /// Soruları verilen kaynaklara göre cevapla (Gemini dosya arama deposu).
  bool get examUseSources => _p.getBool('examUseSources') ?? false;
  Future<void> setExamUseSources(bool v) async {
    await _p.setBool('examUseSources', v);
    notifyListeners();
  }

  /// Hangi bölümün kaynakları da kullanılsın (0: yalnız ortak kaynaklar).
  int get examSourceSection => (_p.getInt('examSourceSection') ?? 0).clamp(0, 20).toInt();
  Future<void> setExamSourceSection(int v) async {
    await _p.setInt('examSourceSection', v.clamp(0, 20).toInt());
    notifyListeners();
  }

  /// Bilinen kaynak depoları (depo başlığı -> Google'daki depo adı).
  Map<String, String> get examSourceStores {
    try {
      final raw = jsonDecode(_p.getString('examSourceStores') ?? '{}');
      if (raw is Map) return {for (final e in raw.entries) e.key.toString(): e.value.toString()};
    } catch (_) {}
    return <String, String>{};
  }

  Future<void> setExamSourceStores(Map<String, String> v) async {
    await _p.setString('examSourceStores', jsonEncode(v));
    notifyListeners();
  }

  /// Zamanlayıcı saati gelince tarama da kendiliğinden başlasın (kamera görüntüsü geldiyse).
  bool get examTimerAutoscan => _p.getBool('examTimerAutoscan') ?? true;
  Future<void> setExamTimerAutoscan(bool v) async {
    await _p.setBool('examTimerAutoscan', v);
    notifyListeners();
  }

  /// Bir modelin cevabı için beklenen süre (sn); dolunca sıradaki model denenir.
  int get examWaitLimit => (_p.getInt('examWaitLimit') ?? 240).clamp(20, 600).toInt();
  Future<void> setExamWaitLimit(int v) async {
    await _p.setInt('examWaitLimit', v.clamp(20, 600).toInt());
    notifyListeners();
  }

  /// 'high': Gemini'den en yüksek düşünme düzeyi istenir; 'auto': modelin kendi varsayılanı.
  String get examThinking => _p.getString('examThinking') == 'auto' ? 'auto' : 'high';
  Future<void> setExamThinking(String v) async {
    await _p.setString('examThinking', v == 'auto' ? 'auto' : 'high');
    notifyListeners();
  }

  /// Gemini görüntüyü yüksek çözünürlükte okusun.
  bool get examHighResolution => _p.getBool('examHighResolution') ?? true;
  Future<void> setExamHighResolution(bool v) async {
    await _p.setBool('examHighResolution', v);
    notifyListeners();
  }

  /// Sınav sorularını kim çözsün (Windows'taki ayarın aynısı): 'gemini' | 'claude' | 'openai' | 'modal'
  /// = yalnız o firma, dolu yuvaları sırayla; 'multi' = "Sınav" işaretli modellerin hepsi, aynı anda.
  static const List<String> examSolvers = ['gemini', 'claude', 'openai', 'modal', 'multi'];
  String get examSolver {
    final v = _p.getString('examSolver');
    return examSolvers.contains(v) ? v! : 'gemini';
  }

  Future<void> setExamSolver(String v) async {
    await _p.setString('examSolver', examSolvers.contains(v) ? v : 'gemini');
    notifyListeners();
  }

  /// Yerel yapay zekanın (telefondaki dil modeli) yapay zeka listesindeki yeri (Windows: local_mode): 'off' kapalı, 'first' ilk sırada,
  /// 'last' son sırada, 'fallback' yalnız ötekilere ulaşılamazsa (varsayılan). Sınav ve Eğitim bölümlerinde geçerli.
  String get localMode {
    final v = _p.getString('localMode');
    return localModes.contains(v) ? v! : localDefaultMode;
  }

  Future<void> setLocalMode(String v) async {
    await _p.setString('localMode', localModes.contains(v) ? v : localDefaultMode);
    notifyListeners();
  }

  /// Sınav ekranı açıkken sesli komutlar dinlensin ("taramayı başlat", "durdur", "tekrar oku", "yeni test", "durum").
  bool get examVoiceCommands => _p.getBool('examVoiceCommands') ?? true;
  Future<void> setExamVoiceCommands(bool v) async {
    await _p.setBool('examVoiceCommands', v);
    notifyListeners();
  }

  bool get examReadAnswers => _p.getBool('examReadAnswers') ?? true;
  Future<void> setExamReadAnswers(bool v) async {
    await _p.setBool('examReadAnswers', v);
  }

  /// Cevaplar arasında beklenen süre (sn; 0–10).
  int get examAnswerGap => (_p.getInt('examAnswerGap') ?? 2).clamp(0, 10).toInt();
  Future<void> setExamAnswerGap(int v) async {
    await _p.setInt('examAnswerGap', v.clamp(0, 10).toInt());
  }

  /// PDF dosyası bir istekte en çok bu kadar sayfa olarak gönderilir (1–20).
  int get examPdfPages => (_p.getInt('examPdfPages') ?? 2).clamp(1, 20).toInt();
  Future<void> setExamPdfPages(int v) async {
    await _p.setInt('examPdfPages', v.clamp(1, 20).toInt());
  }

  /// Programın talimatına eklenen kullanıcı notu.
  String get examExtraInstruction => _p.getString('examExtraInstruction') ?? '';
  Future<void> setExamExtraInstruction(String v) async {
    await _p.setString('examExtraInstruction', v);
  }

  /// Süren sınav oturumu (cevaplar, sıradaki soru): program kapanıp açılınca kaldığı yerden devam eder.
  String? get examSession => _p.getString('examSession');
  Future<void> setExamSession(String v) async {
    await _p.setString('examSession', v);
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
