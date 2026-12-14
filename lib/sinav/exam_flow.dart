/// Sınav akışı (Windows programındaki sk/flow.py ile aynı düzen): kamera taraması ->
/// kare seçimi -> yapay zeka -> cevapların kaydı (cevaplar.txt, tarama PDF'i) -> aralıklı
/// sesli okuma. Komutlar: taramayı başlat, durdur, cevapları yeniden oku, yeni test.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../app_services.dart';
import '../core/app_log.dart';
import '../core/system_channel.dart';
import '../rag/cloud_engines.dart';
import '../rag/local_mode.dart'
    show ocrJoin, localPassageHead, vocabularyLoaded, setVocabulary, qualityTableLoaded, setQualityTable;
import 'exam_answers.dart';
import 'exam_frames.dart';
import 'exam_prompts.dart';
import 'exam_say.dart';
import 'exam_session.dart';
import 'exam_system.dart';
import 'framing.dart' as fr;
import 'guidance.dart' as gd;
import 'imaging.dart' as imaging;
import 'jpeg_pdf.dart';
import 'pdf_pages.dart';
import 'question_spotter.dart';
import 'shortcuts.dart';
import 'video.dart' as vid;

enum ExamPhase { idle, scanning, preparing, sending, reading, asking, waiting, listening }

/// 16 kHz, tek kanal, 16 bit ham sesten WAV dosyası (Windows: gemini.wav_bytes).
Uint8List wavFromPcm(Uint8List pcm, {int rate = 16000}) {
  final head = ByteData(44);
  void tag(int at, String t) {
    for (var i = 0; i < 4; i++) {
      head.setUint8(at + i, t.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  head.setUint32(4, 36 + pcm.length, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  head.setUint32(16, 16, Endian.little);
  head.setUint16(20, 1, Endian.little);
  head.setUint16(22, 1, Endian.little);
  head.setUint32(24, rate, Endian.little);
  head.setUint32(28, rate * 2, Endian.little);
  head.setUint16(32, 2, Endian.little);
  head.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  head.setUint32(40, pcm.length, Endian.little);
  return Uint8List.fromList([...head.buffer.asUint8List(), ...pcm]);
}

/// Sesle okunan soruyu dinleyen fonksiyon: (dikte metni, WAV ya da null, neden: word | done | nospeech | stopped).
typedef ExamListener = Future<(String, Uint8List?, String)> Function(bool Function() cancelled);

/// Sorulan soru (testi bitir onayı, Devam / Tekrar / Bitir, yeni bölüm): ekranda düğme, sesle cevap.
class ExamMenu {
  const ExamMenu(this.kind, this.options, this.text);
  final String kind;
  final List<String> options;
  final String text;
}

const double guideInterval = 0.25; // sesle konumlandırmada ölçüm aralığı (sn)
const double edgeStill = 0.3; // kâğıt kenarı ölçümü için en az bu kadar durgunluk
const double scanGrace = 6.0; // süre dolduktan sonra son kare için beklenen süre
const double stallSeconds = 8.0; // bu kadar süre kare gelmezse kamera kopmuş sayılır
const List<int> scanCues = [30, 10]; // kalan süre bu saniyelere inince söylenir
const int maxRejected = 2; // art arda en çok bu kadar tarama "gönderilmeyecek kadar kötü" diye geri çevrilir
const Duration usualLimit = Duration(seconds: 150); // olağan bekleme süresi
const int pdfParallel = 3; // PDF parçalarından aynı anda en çok bu kadarı sorulur
const double memoryEvery = 5.0; // taramada bellek bu kadar saniyede bir okunur (günlüğe yazılır)
const int memoryFloorMb = 250; // iOS'ta kalan bellek bunun altına inerse tarama erken biter (kapanmaya karşı)
const String sayScanMemoryLow = 'Telefonun belleği azaldı; tarama erken bitirildi, alınan kareler gönderiliyor.';
const double repeatGap = 1.0; // tekrarda cevaplar arasındaki bekleme (sn)
const String rejectedText =
    'Tarama gönderilmedi: karelerin neredeyse hiçbirinde net görüntü yok. Kamerayı sayfaya doğrultup yeniden tarayın.';
const String forcedText = 'Tarama yine kötü görünüyor; bu kez gönderiliyor.';

class ExamFlow extends ChangeNotifier {
  ExamFlow(
    this.s, {
    Future<FrameMeasure?> Function(Uint8List jpeg)? measure,
    Future<Directory?> Function()? root,
    Future<List<PdfPageShot>> Function(String path, {void Function(int done, int total)? onPage, bool Function()? cancelled})?
        pdfReader,
    Future<FrameView?> Function(Uint8List jpeg, String orientation, bool edges)? view,
    Future<Uint8List> Function(Uint8List jpeg, imaging.EnhanceOptions options)? render,
    Future<Uint8List> Function(Uint8List jpeg, String orientation)? rotate,
    vid.Mp4Encoder? encodeMp4,
  })  : _encodeMp4 = encodeMp4 ?? SystemChannel.encodeMp4,
        _measure = measure ?? ((jpeg) => Isolate.run(() => FrameMeasure.ofJpeg(jpeg))),
        _view = view ?? ((jpeg, o, e) => Isolate.run(() => FrameView.ofJpeg(jpeg, orientation: o, edges: e))),
        _render = render ?? ((jpeg, o) => Isolate.run(() => imaging.renderJpeg(jpeg, o))),
        _rotate = rotate ?? ((jpeg, o) => Isolate.run(() => imaging.rotateJpeg(jpeg, o))),
        _root = root ?? _defaultRoot,
        _pdfReader = pdfReader ?? readPdfPages,
        session = ExamSession.decode(s.settings.examSession);

  final AppServices s;
  final Future<FrameMeasure?> Function(Uint8List jpeg) _measure;

  /// Karenin piksel ölçüsü (sesle konumlandırma, kadraj kontrolü, karenin sorunu), fotoğraf iyileştirme ve yazı tanıma için çevirme.
  final Future<FrameView?> Function(Uint8List jpeg, String orientation, bool edges) _view;
  final Future<Uint8List> Function(Uint8List jpeg, imaging.EnhanceOptions options) _render;
  final Future<Uint8List> Function(Uint8List jpeg, String orientation) _rotate;

  /// JPEG karelerinden MP4 (soru videosu, deneme çekimi; telefonun kendi kodlayıcısı).
  final vid.Mp4Encoder _encodeMp4;

  /// Deneme çekimi sürüyor mu ("deneme çekimi zaten sürüyor").
  bool _trialRunning = false;

  /// Oturum boyunca yazı yönü ("Yazının yönünü kendiliğinden bul" açıkken).
  final imaging.OrientationFinder finder = imaging.OrientationFinder();
  Float32List? _lookSig;
  double _lookAt = -100;

  /// Son taramada tam görülmeyen sorular (sayfa notu için).
  List<int> _scanIncomplete = [];
  final Future<Directory?> Function() _root;
  final Future<List<PdfPageShot>> Function(String path, {void Function(int done, int total)? onPage, bool Function()? cancelled})
      _pdfReader;

  /// Son gönderimle ilgili notlar (ör. cevaplanamayan PDF parçası).
  final List<String> notes = [];

  /// Cevaplar ve sıradaki soru (program kapanıp açılınca kaldığı yerden devam eder).
  ExamSession session;

  ExamPhase phase = ExamPhase.idle;
  String status = 'Hazır.';
  String error = '';
  String scanReport = '';

  /// Çekim bitince, gönderimden önce çağrılır (iPhone: "Bağlantılar hep açık" kapalıysa internete dönüş kestirmesi; açıksa
  /// internet yoksa hücresel kestirmesi). Ekran verir.
  Future<void> Function()? afterCamera;

  /// Elle kestirme ("kamera bağlantısını onar", "bluetooth'u yenile"…): adımın adı verilir, söylenecek sonuç döner. Ekran verir;
  /// yoksa (Samsung) kestirme yoktur.
  Future<String> Function(String step)? runShortcutStep;

  /// Son çekimin küçük resmi (ana ekranda "Son fotoğraf"; eski: lastShot) ve bilgisi; her yeni çekimde [lastShotId] artar.
  Uint8List? lastShot;
  String lastShotInfo = '';
  int lastShotId = 0;

  /// Taramanın kalan süresi (sn).
  int scanLeft = 0;

  bool _cancel = false;
  int _rejected = 0;
  bool _disposed = false;

  bool get busy => phase != ExamPhase.idle || auto;

  /// Sınav kayıtlarının (cevaplar.txt, tarama PDF'leri) kök klasörü. iPhone'da programın Belgeler klasörü (Dosyalar uygulamasında
  /// görünür). Android'de programın kendi klasörü telefonda hiçbir yerden görünmediği için kayıtlar telefonun ortak Belgeler
  /// klasörüne yazılır: Dâhili depolama/Documents/EgitimAsistanim/Sinav ("Dosyalarım"da ve bilgisayarda görünür); oraya
  /// yazılamazsa (eski Android) programın kendi klasörü.
  static Future<Directory?> _defaultRoot() async {
    Directory? private;
    try {
      private = Directory('${(await getApplicationDocumentsDirectory()).path}/Sinav');
    } catch (_) {}
    if (Platform.isAndroid) {
      final shared = await _sharedRoot(private);
      if (shared != null) return shared;
    }
    return private;
  }

  static bool _sharedTried = false;
  static Directory? _shared;

  /// Android: ortak Belgeler klasöründeki kayıt kökü (yazılabildiği denenir; ilk kullanımda eski kayıtlar programın kendi
  /// klasöründen buraya taşınır). Yazılamazsa null.
  static Future<Directory?> _sharedRoot(Directory? private) async {
    if (_sharedTried) return _shared;
    _sharedTried = true;
    try {
      final ext = await getExternalStorageDirectory(); // /storage/emulated/0/Android/data/<paket>/files
      if (ext == null || !ext.path.contains('/Android/')) return null;
      final base = ext.path.substring(0, ext.path.indexOf('/Android/'));
      final dir = Directory('$base/Documents/EgitimAsistanim/Sinav');
      await dir.create(recursive: true);
      // her seferinde yeni ad: program silinip yeniden kurulunca eski kurulumun bıraktığı dosyaya yazılamaz
      final probe = File('${dir.path}/.yazma_denemesi_${DateTime.now().microsecondsSinceEpoch}.txt');
      await probe.writeAsString('1', flush: true);
      await probe.delete();
      _shared = dir;
      AppLog.add('[kayit] sinav kayitlari: ${dir.path}');
      if (private != null) await _moveOld(private, dir);
    } catch (e) {
      AppLog.add('[kayit] ortak Belgeler klasorune yazilamadi, programin kendi klasoru kullaniliyor: $e');
    }
    return _shared;
  }

  /// Programın kendi klasöründeki eski kayıtlar (adı 14 rakamlı klasörler) ortak klasöre taşınır: dosyalar kopyalanır, kopya
  /// tamamsa eskisi silinir; ortak klasörde aynı adlı dosya varsa üzerine yazılmaz.
  static Future<void> _moveOld(Directory from, Directory to) async {
    try {
      if (!await from.exists()) return;
      var moved = 0;
      await for (final e in from.list()) {
        if (e is! Directory) continue;
        final name = e.uri.pathSegments.where((p) => p.isNotEmpty).last;
        if (!RegExp(r'^\d{14}$').hasMatch(name)) continue;
        try {
          if (await _copyTree(e, Directory('${to.path}/$name'))) {
            await e.delete(recursive: true);
            moved++;
          }
        } catch (_) {}
      }
      if (moved > 0) AppLog.add('[kayit] $moved eski sinav kaydi ortak Belgeler klasorune tasindi');
    } catch (_) {}
  }

  static Future<bool> _copyTree(Directory src, Directory dst) async {
    await dst.create(recursive: true);
    var ok = true;
    await for (final e in src.list()) {
      final name = e.uri.pathSegments.where((p) => p.isNotEmpty).last;
      if (e is Directory) {
        ok = await _copyTree(e, Directory('${dst.path}/$name')) && ok;
      } else if (e is File) {
        final target = File('${dst.path}/$name');
        try {
          if (!await target.exists()) await e.copy(target.path);
          if (await target.length() != await e.length()) ok = false;
        } catch (_) {
          ok = false;
        }
      }
    }
    return ok;
  }

  static final Set<ExamFlow> _busyFlows = {};

  /// Herhangi bir sınav akışı iş üstünde mi (eski kayıtlar test sürerken silinmez).
  static bool get anyBusy => _busyFlows.isNotEmpty;

  void _set(ExamPhase p, String text) {
    if (p == ExamPhase.idle && !auto) {
      _busyFlows.remove(this);
    } else {
      _busyFlows.add(this);
    }
    if (p == ExamPhase.idle) {
      _noticeTimer?.cancel();
      _noticeTimer = null;
    }
    phase = p;
    status = text;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _busyFlows.remove(this);
    _disposed = true;
    _cancel = true;
    _noticeTimer?.cancel();
    final w = _replyWaiter;
    if (w != null && !w.isCompleted) w.complete(null);
    super.dispose();
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _clock([String sep = ':']) {
    final n = DateTime.now();
    return '${_two(n.hour)}$sep${_two(n.minute)}$sep${_two(n.second)}';
  }

  /// Kayıt klasörü: `Sinav/yılaygünsaatdakikasaniye`. Açılamazsa null (kayıt yazılmaz, akış sürer).
  Future<Directory?> _folder() async {
    try {
      final root = await _root();
      if (root == null) return null;
      if (session.folder.isEmpty) {
        final n = DateTime.now();
        session.folder = '${n.year}${_two(n.month)}${_two(n.day)}${_two(n.hour)}${_two(n.minute)}${_two(n.second)}';
      }
      final sub = session.sectionFolder;
      final dir = Directory('${root.path}/${session.folder}${sub.isEmpty ? '' : '/$sub'}');
      await dir.create(recursive: true);
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _write(String name, List<int> bytes) async {
    final dir = await _folder();
    if (dir == null) return null;
    try {
      await File('${dir.path}/$name').writeAsBytes(bytes, flush: true);
      return name;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveAnswers() async {
    final dir = await _folder();
    try {
      if (dir != null) await File('${dir.path}/cevaplar.txt').writeAsString(session.fileText, flush: true);
    } catch (_) {}
    try {
      await s.settings.setExamSession(session.encode());
    } catch (_) {}
  }

  /// Sesli söyler ve bitmesini bekler ("Cevapları sesli oku" kapalıysa ya da ses yoksa hiçbir şey yapmaz).
  /// [answer]: cevap okuması; "Cevabı Gemini sesiyle oku" açıksa Gemini'nin sesiyle (alınamazsa telefonun sesiyle).
  Future<void> _say(String text, {bool answer = false}) async {
    if (text.isEmpty || !s.settings.examReadAnswers || _cancel) return;
    lastSaid = text;
    onSay?.call(text);
    final tts = s.tts;
    if (tts == null) return;
    _speaking++;
    try {
      if (answer && s.settings.examGeminiVoice) {
        final key = (s.settings.engines.keys[AiFirm.gemini] ?? '').trim();
        final pcm = key.isEmpty ? null : await s.geminiVoice.speakPcm(text, [key]);
        if (pcm != null && !_cancel) {
          await tts.playPcm(pcm.$1, pcm.$2);
          return;
        }
      }
      await tts.speak(text);
    } catch (_) {
    } finally {
      _speaking--;
    }
  }

  /// Sessiz bekleyişte kısa bilgi ("Cevap bekleniyor"): o sırada başka bir şey söyleniyorsa atlanır.
  void _sayAside(String text) {
    if (_speaking > 0 || _cancel || _disposed || text.isEmpty || !s.settings.examReadAnswers) return;
    onSay?.call(text);
    final tts = s.tts;
    if (tts == null) return;
    _speaking++;
    unawaited(tts.speak(text).catchError((Object _) {}).whenComplete(() => _speaking--));
  }

  /// [first] hemen, sonra [every] aralıkla [repeat] söylenir (aşama [during] iken). Akış boşa dönünce kendiliğinden durur.
  void _notices(String first, String repeat, Duration every, ExamPhase during) {
    if (first.isNotEmpty) _sayAside(first);
    _noticeTimer?.cancel();
    _noticeTimer = Timer.periodic(every, (_) {
      if (phase == during) _sayAside(repeat);
    });
  }

  Timer? _noticeTimer;

  /// "… gönderildi, cevap bekleniyor" ve aralıklı "Cevap bekleniyor" (ayar açıksa). Sınamada aralık kısaltılır.
  Duration waitingEvery = stillWaitingEvery;
  void _progressNotices() {
    if (s.settings.examSpokenProgress) _notices(sayQuestionSent, sayStillWaiting, waitingEvery, ExamPhase.sending);
  }

  void _gapNotices() {
    if (s.settings.examGapNarration) {
      _notices('', sayGapChecking, Duration(seconds: s.settings.examGapNarrationSeconds), ExamPhase.preparing);
    }
  }

  /// Kayıt sırasında çıkan notlar (ör. bölümün soru sayısından büyük numara) ekrana alınır.
  void _takeNotes() {
    for (final note in session.notes) {
      if (!notes.contains(note)) notes.add(note);
    }
  }

  // ---------------------------------------------------------------- soru sorma

  /// Söylenen her cümle buraya da bildirilir (sınamalar ve günlük için).
  void Function(String text)? onSay;

  /// Sorulan soru (yoksa null).
  ExamMenu? menu;

  /// "Bir daha söyle" için son söylenen cümle.
  String lastSaid = '';

  /// Bir soruştan sonra cevap için beklenen süre (sınamada kısaltılır).
  Duration menuTimeout = menuWait;

  int _speaking = 0;
  Completer<String?>? _replyWaiter;
  String? _reply;

  /// Sorulan soruya cevap (ekrandaki düğme ya da sesli komut): yes/no, continue/again/finish. Alındıysa true.
  bool reply(String name) {
    final m = menu;
    if (m == null || !m.options.contains(name)) return false;
    _reply = name;
    final w = _replyWaiter;
    if (w != null && !w.isCompleted) w.complete(name);
    unawaited(s.stopSpeaking().catchError((Object _) {})); // soru hâlâ okunuyorsa kesilir
    return true;
  }

  /// Soruyu söyler ve cevabı bekler; cevap gelmezse en çok [reminderLimit] kez yeniden sorar. Dönüş: seçenek ya da null.
  Future<String?> _askUser(String kind, String text, String again, List<String> options) async {
    String? answer;
    for (var attempt = 1; attempt <= reminderLimit + 1; attempt++) {
      final prompt = attempt == 1 ? text : reask(again, attempt);
      _reply = null;
      final waiter = _replyWaiter = Completer<String?>();
      menu = ExamMenu(kind, options, prompt);
      _set(ExamPhase.asking, prompt);
      await _say(prompt);
      if (_cancel) break;
      final got = _reply ?? await waiter.future.timeout(menuTimeout, onTimeout: () => null);
      if (_cancel) break;
      if (got != null && options.contains(got)) {
        answer = got;
        break;
      }
    }
    _replyWaiter = null;
    menu = null;
    if (!_disposed) notifyListeners();
    return answer;
  }

  // ---------------------------------------------------------------- okuma komutları ve bölümler

  String get _readyText => session.finished ? 'Test tamamlandı. Yeni tarama yeni sınavı başlatır.' : _ready;

  /// Tarama / PDF başlarken: tamamlanmış testten sonra yeni sınav açılır; sınavın ilk işinde bölüm düzeni ayarlardan alınır.
  Future<void> _beginExam() async {
    if (session.finished) {
      session.clear();
      await _saveAnswersState();
      await _say(sayStartingNew);
    }
    if (!session.started) {
      session.started = true;
      if (session.answers.isEmpty && session.section == 0) {
        session.sectionPlan = s.settings.examSectionPlan;
        session.section = session.sectionPlan.isEmpty ? 0 : 1;
      }
      await _saveAnswersState();
      if (session.section > 0) await _say(sectionStart(session.section, session.sectionQuestions));
    }
  }

  Future<bool> _speakOnce(String text) async {
    if (busy) return false;
    _cancel = false;
    _set(ExamPhase.reading, text);
    await _say(text);
    _set(ExamPhase.idle, _readyText);
    return true;
  }

  // ---------------------------------------------------------------- eski kayıtları silme
  /// Seçilen süre içinde oluşturulmuş / değişmiş sınav kayıt klasörleri (adı 14 rakam: yılaygünsaatdakikasaniye).
  Future<List<Directory>> cleanupFolders(String window, {DateTime? now}) async {
    final entry = cleanupWindows.where((w) => w.$1 == window).firstOrNull;
    if (entry == null) throw ArgumentError(window);
    final root = await _root();
    final out = <Directory>[];
    if (root == null || !await root.exists()) return out;
    final limit = entry.$3 == null ? null : (now ?? DateTime.now()).subtract(Duration(seconds: entry.$3!));
    try {
      // ortak Belgeler klasöründe başka kurulumun bıraktığı klasörler okunamayabilir: liste yarıda kalırsa bulunanlarla devam
      await for (final e in root.list()) {
        if (e is! Directory) continue;
        final name = e.uri.pathSegments.where((p) => p.isNotEmpty).last;
        if (!RegExp(r'^\d{14}$').hasMatch(name)) continue;
        try {
          if (limit == null || !(await e.stat()).modified.isBefore(limit)) out.add(e);
        } catch (_) {}
      }
    } catch (_) {}
    out.sort((a, b) => a.path.compareTo(b.path));
    return out;
  }

  /// Kayıtları siler; test sürerken silmez (null döner). Dönüş: silinen kayıt sayısı.
  Future<int?> cleanup(String window) async {
    if (busy) return null;
    final folders = await cleanupFolders(window);
    for (final f in folders) {
      try {
        await f.delete(recursive: true);
      } catch (_) {}
    }
    // Açık sınavın klasörü silindiyse sıradaki işte yenisi açılır (cevaplar bellekte durur)
    final root = await _root();
    if (session.folder.isNotEmpty && root != null && !await Directory('${root.path}/${session.folder}').exists()) {
      session.folder = '';
      await _saveAnswersState();
    }
    return folders.length;
  }

  // ---------------------------------------------------------------- sesli raporlar ve sesle ayar
  /// Raporların bilgi kaynağı (ekran verir); null ise okunamayanlar "okunamadı" diye söylenir.
  ExamSystem? system;

  /// Wi-Fi kameranın pili (ekran verir): null | 'charging' | 0…4 (bkz. lookcam_battery.dart).
  Object? Function()? cameraBattery;

  /// Kendiliğinden uyarı (ör. kamera şarjı düşük): o sırada başka bir şey söylenmiyorsa araya söylenir.
  void notice(String text) => _sayAside(text);

  /// Bilgi komutu: boştayken olağan okuma; iş sürerken (tarama, gönderme) araya kısa bilgi olarak söylenir.
  Future<bool> _inform(Future<String> Function() make) async {
    if (!busy) {
      _cancel = false;
      _set(ExamPhase.reading, 'Bilgi hazırlanıyor…');
      final text = await make();
      await _say(text);
      _set(ExamPhase.idle, _readyText);
      return true;
    }
    _sayAside(await make());
    return true;
  }

  /// Raporun cümlesi (ağ yoklaması birkaç saniye sürebilir).
  Future<String> reportText(String kind) async {
    final sys = system;
    final phone = sys?.phone ?? true;
    Future<T> read<T>(Future<T> Function(ExamSystem) get, T fallback) async {
      if (sys == null) return fallback;
      try {
        return await get(sys);
      } catch (_) {
        return fallback;
      }
    }

    switch (kind) {
      case 'internet':
        final (network, reachable, engines) = await read((x) => x.internet(), (false, false, const <(String, bool)>[]));
        return reportInternet(network, reachable, engines: engines, phone: phone);
      case 'microphone':
        final (ok, names) = await read((x) => x.microphone(), (listener != null, const <String>[]));
        return reportMicrophone(ok, names);
      case 'headphones':
        final (ok, names) = await read<(bool?, List<String>)>((x) => x.outputs(), (null, const <String>[]));
        return reportHeadphones(ok, names);
      case 'sound':
        final (ok, _) = await read<(bool?, List<String>)>((x) => x.outputs(), (null, const <String>[]));
        return reportSound(s.settings.speechVolume, ok);
      case 'battery':
        final b = await read<BatteryInfo?>((x) => x.battery(), null);
        if (b == null) return reportBattery(null, phone: phone);
        return reportBattery(b.percent, charging: b.charging, lowPower: b.lowPower, phone: phone, hasBattery: b.hasBattery);
      case 'thermal':
        return reportThermal(await read<int?>((x) => x.thermal(), null), phone: phone);
      case 'memory':
        final (available, footprint, disk) = await read<(int?, int?, int?)>((x) => x.memory(), (null, null, null));
        return reportMemory(availableMb: available, footprintMb: footprint, freeDiskMb: disk);
      case 'camera':
        final camera = s.settings.camera;
        return reportCamera(cameraSourceName(camera.kind),
            live: sys?.cameraLive ?? false,
            highQuality: camera.highQuality,
            seriesGuidance: s.settings.examSeriesGuidance,
            scanSeconds: s.settings.examScanSeconds,
            captureSeconds: s.settings.examCaptureSeconds,
            preview: !s.settings.examPreviewOff,
            pending: session.pending.length,
            guidance: s.settings.examGuidance,
            battery: cameraBattery?.call());
      case 'camera_battery':
        return reportCameraBattery(cameraBattery?.call());
      case 'general':
        return reportGeneral([
          for (final k in const ['internet', 'headphones', 'microphone', 'sound', 'battery', 'thermal', 'memory']) await reportText(k),
        ]);
    }
    return sayNothingToRepeat;
  }

  /// "İnternet raporu", "şarj durumu", "ram durumu", "genel rapor"…
  Future<bool> report(String kind) async {
    if (!reportKinds.contains(kind)) return false;
    return _inform(() => reportText(kind));
  }

  /// "Sesi aç", "sesi kıs", "sesi yüzde elli yap": programın konuşma sesi. [action]: "up" | "down" | yüzde (int).
  Future<bool> changeVolume(Object action) async {
    final before = s.settings.speechVolume;
    final (target, text) = volumeTarget(before, action);
    if (target != before) await s.settings.setSpeechVolume(target);
    return _inform(() async => text);
  }

  /// Sesle kamera ayarı: "quality" (yüksek / düşük), "series_guidance", "preview". Çekim sürerken değiştirilmez.
  /// Sesle kamera ayarı. [value]: true / false ya da komut adındaki değer ("1", "rotate180"…).
  Future<bool> changeSetting(String name, Object value) async {
    if (phase == ExamPhase.scanning || phase == ExamPhase.listening) return _inform(() async => sayCameraSettingBusy);
    final v = value is bool ? (value ? '1' : '0') : '$value';
    final on = v == '1';
    final String text;
    switch (name) {
      case 'quality':
        final camera = s.settings.camera;
        text = cameraQuality(on, already: camera.highQuality == on);
        if (camera.highQuality != on) await s.settings.setCamera(camera.copyWith(highQuality: on));
      case 'guidance':
        // Düz "konumlandırmayı aç / kapat": tek soru yönlendirmesi ile toplu çekimdeki destek birlikte değişir
        text = cameraGuidance(on, already: s.settings.examGuidance == on && s.settings.examSeriesGuidance == on);
        await s.settings.setExamGuidance(on);
        await s.settings.setExamSeriesGuidance(on);
      case 'series_guidance':
        text = cameraSeriesGuidance(on, already: s.settings.examSeriesGuidance == on);
        await s.settings.setExamSeriesGuidance(on);
      case 'preview':
        text = cameraPreview(on, already: s.settings.examPreviewOff == !on);
        await s.settings.setExamPreviewOff(!on);
      case 'guidance_frame':
        final frame = on ? 1 : 0;
        final orientation = frameOrientationOf(s.settings.examImageOrientation, frame);
        text = cameraFrame(on, orientation, already: s.settings.examGuidanceFrame == frame);
        await s.settings.setExamGuidanceFrame(frame);
        finder.reset(s.settings.examImageOrientation);
      case 'image_orientation':
        if (!gd.orientations.contains(v)) return false;
        if (frameOrientationOf(v, s.settings.examGuidanceFrame) != v) {
          return _inform(() async => cameraOrientationRefused(s.settings.examGuidanceFrame == 1));
        }
        text = cameraOrientation(v, already: s.settings.examImageOrientation == v);
        await s.settings.setExamImageOrientation(v);
        finder.reset(v);
      case 'enhancement':
        final level = (int.tryParse(v) ?? 1).clamp(0, 2).toInt();
        text = cameraEnhancement(level, already: s.settings.examEnhancement == level);
        await s.settings.setExamEnhancement(level);
      case 'video':
        text = cameraVideoSend(on, already: s.settings.examVideoToGemini == on);
        await s.settings.setExamVideoToGemini(on);
      case 'video_seconds':
        // Soru videosu tek soru çekimiyle aynı sürededir (eski videoSeconds = çekim süresi)
        final asked = int.tryParse(v) ?? s.settings.examCaptureSeconds;
        final seconds = asked.clamp(videoSecondsRange.$1, videoSecondsRange.$2).toInt();
        text = cameraVideoSeconds(seconds, clamped: seconds != asked, already: s.settings.examCaptureSeconds == seconds);
        await s.settings.setExamCaptureSeconds(seconds);
      default:
        return false;
    }
    return _inform(() async => text);
  }

  /// Kadraj ile görüntü yönü uyumu (Windows: settings.frame_orientation).
  static String frameOrientationOf(String orientation, int frame) {
    final quarter = orientation == 'right90' || orientation == 'left90';
    if (frame == 1) return quarter ? orientation : 'right90';
    return quarter ? 'normal' : orientation;
  }

  /// Adlandırılmış komut: "report:battery", "volume:50", "volume:up", "set:preview:0" (bkz. examNamedCommand).
  Future<bool> named(String name) {
    final parts = name.split(':');
    if (parts.length == 2 && parts[0] == 'shortcut') return _shortcut(parts[1]);
    if (parts.length == 2 && parts[0] == 'report') return report(parts[1]);
    if (parts.length == 2 && parts[0] == 'volume') return changeVolume(int.tryParse(parts[1]) ?? parts[1]);
    if (parts.length == 3 && parts[0] == 'set') return changeSetting(parts[1], parts[2]);
    return Future.value(false);
  }

  Future<bool> _shortcut(String step) async {
    final run = runShortcutStep;
    if (run == null) return _speakOnce(sayShortcutUnsupported);
    final text = await run(step);
    if (text.isNotEmpty) notice(text);
    return true;
  }

  // ---------------------------------------------------------------- sesle soru okuma ve ortak paragraf
  /// Dinleyici (ekran verir: telefondaki konuşma tanıma); yoksa soru sesle okunamaz.
  ExamListener? listener;

  /// İngilizce dikte (eski englishDictation): aynı ses İngilizce tanıyıcıdan geçer (ekran verir; yoksa yapılmaz).
  Future<String> Function(Uint8List wav)? englishOf;

  /// En son okunan sorunun dikte metni ("ne duydun").
  String lastHeard = '';
  List<int> _lastNumbers = [];

  /// "Ne duydun": en son okunan sorunun yazıya dökülmüş hâli.
  Future<bool> sayHeard() => _speakOnce(lastHeard.isEmpty ? sayNothingHeard : heardText(lastHeard));

  /// "Son soruyu sil": en son kaydedilen cevap onay alınarak silinir (yanlış okunan soru yeniden okunabilsin).
  Future<bool> deleteLast() async {
    if (busy) return false;
    final number = session.lastRecorded;
    if (number == null) return _speakOnce(sayNothingToDeleteLast);
    _cancel = false;
    final answer = await _askUser('delete', confirmDeleteLast(number), confirmDeleteLastAgain(number), const ['yes', 'no']);
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return true;
    }
    if (answer != 'yes') {
      await _say(sayDeleteCancelled);
      _set(ExamPhase.idle, _readyText);
      return true;
    }
    session.deleteAnswer(number);
    await _saveAnswers();
    await _say(lastQuestionDeleted(number));
    _set(ExamPhase.idle, _readyText);
    return true;
  }

  /// Numarayı dinler (anlaşılmazsa bir kez daha sorar). Dönüş: numara ya da null.
  Future<int?> _hearNumber(String prompt) async {
    for (final text in [prompt, sayNumberAgain]) {
      final (heard, _, _) = await _listen('Numara bekleniyor: söyleyip “Tamam” deyin.', text);
      if (_cancel) return null;
      final numbers = spokenNumbers(heard);
      if (numbers.isNotEmpty) return numbers.first;
    }
    return null;
  }

  Future<bool> _editStart() async {
    _cancel = false;
    error = '';
    if (listener == null) {
      await _fail(sayNoListener);
      return false;
    }
    if (session.answers.isEmpty) {
      await _say(sayNothingToEdit);
      _set(ExamPhase.idle, _readyText);
      return false;
    }
    return true;
  }

  Future<bool> _editEnd(String text) async {
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return true;
    }
    await _say(text);
    _set(ExamPhase.idle, _readyText);
    return true;
  }

  /// "Numarayı düzelt": kayıtlı bir sorunun numarası sesle değiştirilir (eski numara, yeni numara, onay).
  Future<bool> renumber() async {
    if (busy) return false;
    if (!await _editStart()) return true;
    final old = await _hearNumber(sayAskRenumberFrom);
    if (old == null) return _editEnd(sayEditGivenUp);
    final row = session.answers[old];
    if (row == null) return _editEnd(noSuchRecord(old));
    final next = await _hearNumber(askRenumberTo(old));
    if (next == null) return _editEnd(sayEditGivenUp);
    if (next == old) return _editEnd(sameNumber(old));
    final limit = session.numberLimit;
    if (limit > 0 && next > limit) return _editEnd(numberRejected(next, limit));
    final answer = await _askUser(
      'renumber',
      confirmRenumber(old, next, overwrite: session.answers.containsKey(next)),
      confirmRenumberAgain(old, next),
      const ['yes', 'no'],
    );
    if (answer != 'yes') return _editEnd(sayRenumberCancelled);
    session.renumber(old, next, renumberSpoken(row.spoken, next));
    await _saveAnswers();
    return _editEnd(questionRenumbered(old, next));
  }

  /// "Soru sil": numarası söylenen sorunun kaydı onay alınarak silinir.
  Future<bool> deleteNumber() async {
    if (busy) return false;
    if (!await _editStart()) return true;
    final number = await _hearNumber(sayAskDeleteNumber);
    if (number == null) return _editEnd(sayEditGivenUp);
    if (!session.answers.containsKey(number)) return _editEnd(noSuchRecord(number));
    final answer = await _askUser('delete', confirmDeleteLast(number), confirmDeleteLastAgain(number), const ['yes', 'no']);
    if (answer != 'yes') return _editEnd(sayEditCancelled);
    session.deleteChosen(number);
    await _saveAnswers();
    return _editEnd(chosenQuestionDeleted(number));
  }

  /// Cümleyi söyler, sonra dinler. Dönüş: (bitirme sözcüğü atılmış dikte metni, WAV ya da null, neden).
  Future<(String, Uint8List?, String)> _listen(String statusText, String prompt) async {
    _set(ExamPhase.listening, statusText);
    await _say(prompt);
    if (_cancel) return ('', null, 'stopped');
    final (text, audio, reason) = await listener!(() => _cancel);
    return (stripEndWord(text), audio, reason);
  }

  /// Okunan soruda numara yok (eski askMissingNumber): numara sorulur; "sıradaki" denirse beklenen numara verilir. En çok üç kez sorulur;
  /// alınamazsa null (soru numarasız gider, model sıradaki numarayı verir).
  Future<int?> _askNumber() async {
    final expected = session.expected, limit = session.numberLimit, section = session.sectionQuestions;
    for (var attempt = 1; attempt <= numberAttempts; attempt++) {
      final prompt = attempt == 1 ? sayAskNumber : reask(section > 0 ? askNumberAgainInSection(section) : sayAskNumberAgain, attempt);
      final (heard, _, _) = await _listen('Numara bekleniyor: sorunun numarasını söyleyin.', prompt);
      if (_cancel) return null;
      final number = numberReply(heard, limit, expected);
      if (number != null) return number;
      debugPrint('[sinav] numara anlaşılamadı; duyulan: "$heard"');
    }
    debugPrint('[sinav] numara alınamadı; soru numarasız gidiyor');
    return null;
  }

  /// İki WAV kaydı birleştirilir (kesintiden sonra devam edilen okuma).
  static Uint8List? _joinWav(Uint8List? first, Uint8List? second) {
    if (first == null || first.length <= 44) return second;
    if (second == null || second.length <= 44) return first;
    return wavFromPcm(Uint8List.fromList([...first.sublist(44), ...second.sublist(44)]));
  }

  /// "Soru oku": soru sesli okunur, "Cevapla" (ya da "Gönder") denince yapay zekaya gider. Okuma "Ortak paragraf" diye başlarsa
  /// paragraf kaydedilir ve hangi sorulara ait olduğu sorulur.
  Future<bool> startDictation() async {
    if (busy) return false;
    _cancel = false;
    error = '';
    notes.clear();
    if (listener == null) {
      await _fail(sayNoListener);
      return true;
    }
    if (!_modelsReady()) return false;
    try {
      await _dictate();
    } catch (e) {
      await _fail(e is EngineError ? e.message : 'Soru okunamadı: $e');
    }
    return true;
  }

  Future<void> _dictate() async {
    await _beginExam();
    var prompt = sayListeningNow;
    // "Cevaptan sonra sonraki soruyu iste" açıkken: cevap okununca "Lütfen sonraki soruyu okuyun" denir ve yeniden dinlenir
    while (await _dictateOne(prompt) && s.settings.examAskNextQuestion && !_cancel) {
      prompt = sayNextQuestion;
    }
  }

  /// Bir sorunun okunması ve gönderilmesi. Dönüş: true: soru cevaplandı (sonraki soru istenebilir).
  Future<bool> _dictateOne(String prompt) async {
    var (text, audio, reason) = await _listen('Dinliyorum: soruyu okuyun, bitince “Cevapla” deyin.', prompt);
    // Kesintiden sonra akıllı devam: okuma yarıda kesildiyse en son okunan cümle söylenir, kullanıcı oradan devam eder
    while (reason == 'interrupted' &&
        s.settings.examSmartResume &&
        !_cancel &&
        text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length >= partialMinWords &&
        lastSentence(text).isNotEmpty) {
      final note = continuePartial(passage: false, number: questionNumberIn(text, session.numberLimit), sentence: lastSentence(text));
      final (more, moreAudio, moreReason) = await _listen('Dinliyorum: kaldığınız yerden devam edin, bitince “Cevapla” deyin.', note);
      text = '$text $more'.trim();
      audio = _joinWav(audio, moreAudio);
      reason = moreReason;
    }
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return false;
    }
    if (reason == 'cancelled') {
      final kind = cancelKind(text) ?? 'question';
      if (kind == 'passage') {
        // "Ortak paragraf …" diye okunan paragraf vazgeçildi; soru beklenirken söylendiyse kayıtlı ortak paragraf silinir
        if (passageStartLength(text) > 0) {
          await _passageCancelled();
        } else {
          await _dropPassage();
        }
        return false;
      }
      if (kind == 'skip') {
        // "soruyu atla": okunan soru bırakılır, sıradaki soru okunur
        _set(ExamPhase.idle, 'Soru atlandı.');
        await _say(sayQuestionSkipped);
        return false;
      }
      // "soruyu iptal et": okunan soru gönderilmez
      _set(ExamPhase.idle, 'Okunan soru silindi.');
      await _say(sayQuestionCancelled);
      return false;
    }
    if (passageStartLength(text) > 0) {
      await _passage(stripPassageStart(text));
      return false;
    }
    // Ses kaydı yalnız tek firma Gemini'yken gider (asıl kaynak odur); diğer firmalara yalnız dikte metni gider
    final useAudio = audio != null && s.settings.examDictationAudio && s.settings.examSolver == 'gemini' && reason != 'nospeech';
    if (text.isEmpty && !useAudio) {
      _set(ExamPhase.idle, 'Soru duyulmadı.');
      await _say(sayNoQuestionHeard);
      return false;
    }
    // İngilizce dikte (eski englishDictation): aynı ses İngilizce tanıyıcıdan da geçer
    var english = '';
    final englishOf = this.englishOf;
    if (audio != null && s.settings.examEnglishDictation && englishOf != null) {
      try {
        english = (await englishOf(audio)).trim();
      } catch (e) {
        debugPrint('[sinav] İngilizce dikte yapılamadı: $e');
      }
    }
    lastHeard = text;
    final expected = session.expected;
    // Okunan soruda numara yoksa (ayar açıkken) numara sorulur; söylenen numara sorunun başına yazılır
    if (text.isNotEmpty && s.settings.examAskMissingNumber && questionNumberIn(text, session.numberLimit) == null) {
      final number = await _askNumber();
      if (_cancel) {
        _set(ExamPhase.idle, 'Durduruldu.');
        return false;
      }
      if (number != null) text = numberedQuestion(text, number);
    }
    var question = text.isEmpty ? '(dikte metni boş; ses kaydını dinle)' : text;
    final lead = session.hasPassage ? await _passageImages() : const <Uint8List>[];
    if (lead.isNotEmpty) {
      question = withPassagePages(question, session.passageAll);
    } else if (session.hasPassage && session.passageText.isNotEmpty) {
      question = withPassage(question, session.passageText, session.passageAll);
    }
    try {
      final dir = await _folder();
      if (dir != null) {
        final stamp = _clock().replaceAll(':', '');
        await File('${dir.path}/sesli_$stamp.txt').writeAsString('$question\n', flush: true);
        if (audio != null) await File('${dir.path}/sesli_$stamp.wav').writeAsBytes(audio, flush: true);
      }
    } catch (_) {}
    // Yerel model sesle okunan metni çözer (metin yoksa kullanılmaz)
    String? local = text.isEmpty ? null : question;
    if (local != null && english.isNotEmpty) local = '$question\n(İngilizce tanıyıcı: $english)';
    await _ask(lead, spokenSystem, spokenUserText(question, expected, hasAudio: useAudio, english: english), 'sesli',
        audio: useAudio ? audio : null, localText: local == null ? null : () async => local);
    final answered = _lastNumbers.isNotEmpty && !_cancel;
    session.passageAnswered(_lastNumbers);
    await _saveAnswersState();
    if (!_disposed) notifyListeners();
    return answered;
  }

  Future<void> _dropPassage() async {
    final had = session.hasPassage;
    session.dropPassage();
    await _saveAnswersState();
    final note = had ? sayStoredPassageCancelled : sayNoPassageToCancel;
    _set(ExamPhase.idle, 'Hazır. $note');
    await _say(note);
    if (!_disposed) notifyListeners();
  }

  /// "Paragrafı iptal et": kayıtlı ortak paragraf silinir (kamerayla çekildiyse kare dosyaları klasörde kalır).
  Future<bool> cancelPassage() async {
    if (busy) return false;
    _cancel = false;
    _set(ExamPhase.reading, 'Ortak paragraf siliniyor…');
    await _dropPassage();
    return true;
  }

  /// Okunmakta ya da numaraları beklenen paragraf vazgeçildi (kaydedilmez).
  Future<void> _passageCancelled() async {
    _set(ExamPhase.idle, 'Ortak paragraf iptal edildi.');
    await _say(sayPassageCancelled);
  }

  Future<void> _passage(String first) async {
    var text = first;
    if (text.isEmpty) {
      final (heard, _, reason) = await _listen('Ortak paragraf dinleniyor: bitince “Tamam” deyin.', sayPassagePrompt);
      if (reason == 'cancelled' && !_cancel) return _passageCancelled();
      text = passageStartLength(heard) > 0 ? stripPassageStart(heard) : heard;
    }
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    if (text.isEmpty) {
      _set(ExamPhase.idle, 'Paragraf metni boş kaldı.');
      await _say(sayPassageEmpty);
      return;
    }
    await _passageTargets(sayPassageTaken, text, const []);
  }

  /// Paragrafın hangi sorulara ait olduğu sorulur ve paragraf kaydedilir ([text]: sesle okunan; [jpegs]: kamerayla çekilen kare dosyaları).
  /// Dinleyici yoksa (mikrofon yok) soru sorulmaz: paragraf sıradaki soruya uygulanır.
  Future<void> _passageTargets(String firstPrompt, String text, List<String> jpegs) async {
    var numbers = <int>[];
    final limit = session.numberLimit;
    for (final prompt in listener == null ? const <String>[] : [firstPrompt, sayPassageTargetsAgain]) {
      final (heard, _, reason) = await _listen('Paragraf hangi sorular için? Numaraları söyleyip “Tamam” deyin.', prompt);
      if (_cancel) {
        _set(ExamPhase.idle, 'Durduruldu.');
        return;
      }
      if (reason == 'cancelled') return _passageCancelled(); // "paragrafı iptal et": paragraf kaydedilmez
      numbers = [for (final n in spokenNumbers(heard)) if (limit <= 0 || n <= limit) n];
      if (numbers.isNotEmpty) break;
    }
    final fallback = numbers.isEmpty;
    if (fallback) numbers = [session.expected];
    session.setPassage(text, numbers, jpegs: jpegs);
    await _saveAnswersState();
    final note = fallback ? passageFallback(numbers.first) : passageReady(numbers);
    _set(ExamPhase.idle, 'Hazır. $note');
    await _say(note);
  }

  /// "Son cevabı tekrarla": en son kaydedilen cevap.
  Future<bool> sayLast() {
    final rows = session.rows;
    if (rows.isEmpty) return _speakOnce(sayNothingToReplay);
    var last = rows.first;
    for (final r in rows) {
      if (r.time.compareTo(last.time) > 0 || (r.time == last.time && r.number > last.number)) last = r;
    }
    return _speakOnce(last.spoken);
  }

  /// "Beşinci sorunun cevabını tekrarla".
  Future<bool> sayAnswer(int number) => _speakOnce(session.answers[number]?.spoken ?? noAnswerFor(number));

  /// "Cevapsız soruları söyle".
  Future<bool> sayMissing() {
    final (missing, highest) = session.unanswered;
    return _speakOnce(session.sectionQuestions > 0 ? sectionMissing(missing, session.sectionQuestions) : missingAnswers(missing, highest));
  }

  /// "Durum": cevap sayısı, sıradaki numara ve (bölümlü sınavda) bölüm.
  Future<bool> sayStatus() {
    final text = statusText(session.answers.length, session.expected);
    return _speakOnce(session.section > 0 ? '${sectionHere(session.section, session.sectionQuestions)} $text' : text);
  }

  Future<bool> sayHelp() => _speakOnce(sayHelpText);

  /// "Bir daha söyle": son söylenen cümle aynen yinelenir.
  Future<bool> sayAgain() => _speakOnce(lastSaid.isEmpty ? sayNothingToRepeat : lastSaid);

  Future<void> _readShort(List<ExamRow> rows, double gap) async {
    _set(ExamPhase.reading, '${rows.length} cevap okunuyor.');
    for (var i = 0; i < rows.length; i++) {
      if (_cancel) return;
      await _say(rows[i].shortSpoken);
      if (i + 1 < rows.length && gap > 0 && !_cancel && s.settings.examReadAnswers) {
        await Future<void>.delayed(Duration(milliseconds: (gap * 1000).round()));
      }
    }
  }

  /// Cevapları okur ve ne yapılacağını sorar. Dönüş: "continue" | "finish" | null (durduruldu).
  Future<String?> _review({required bool ending, required bool section}) async {
    final sectionEnd = ending && section;
    while (true) {
      final rows = session.rows;
      if (rows.isEmpty) {
        if (ending) return 'finish';
        await _say(sayNothingToReplay);
        return 'continue';
      }
      _set(ExamPhase.reading, '${rows.length} cevap okunuyor.');
      await _say(sectionEnd ? reviewStartSection(rows.length) : reviewStart(rows.length, ending: ending));
      await _readShort(rows, s.settings.examReplayGap.toDouble());
      if (_cancel) return null;
      final choice = await _askUser(
        'review',
        '${reviewReport(rows.length)} ${sectionEnd ? sayReviewMenuSection : sayReviewMenu}',
        sayReviewMenuAgain,
        const ['continue', 'again', 'finish'],
      );
      if (_cancel) return null;
      if (choice == 'again') continue;
      if (choice == 'finish') return 'finish';
      if (choice == 'continue') {
        await _say(sayReviewBack);
        return 'continue';
      }
      // Üç soruşta da cevap yok: bitirme isteğiyle gelindiyse test tamamlanır, tekrar isteğiyle gelindiyse teste devam edilir
      if (ending) {
        await _say(sayReviewNoAnswer);
        return 'finish';
      }
      await _say('$sayReviewNoAnswer $sayReviewBack');
      return 'continue';
    }
  }

  /// "Cevapları tekrarla": cevaplar kısa okunur (numara ve şık), sonra "Devam, Tekrar ya da Bitir" sorulur.
  Future<bool> review() async {
    if (busy) return false;
    _cancel = false;
    final choice = await _review(ending: false, section: false);
    if (choice == 'finish') {
      await _completeTest('');
    } else {
      _set(ExamPhase.idle, choice == null ? 'Durduruldu.' : _readyText);
    }
    return true;
  }

  /// "Testi bitir": onay istenir; "Testi bitirince cevapları oku" açıksa önce cevaplar okunur.
  Future<bool> endTest() => _end(section: false);

  /// "Bölümü tamamla". Bölümsüz sınavda false döner ([error] nedenini söyler).
  Future<bool> endSection() async {
    if (busy) return false;
    if (session.section <= 0) {
      error = sayNoSections;
      if (!_disposed) notifyListeners();
      return false;
    }
    return _end(section: true);
  }

  Future<bool> _end({required bool section}) async {
    if (busy) return false;
    _cancel = false;
    error = '';
    final answer = await _askUser(
      'confirm_end',
      section ? sayConfirmSectionEnd : sayConfirmEnd,
      section ? sayConfirmSectionEndAgain : sayConfirmEndAgain,
      const ['yes', 'no'],
    );
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return true;
    }
    if (answer != 'yes') {
      // hayır ya da üç soruşta da cevap yok: test / bölüm sürer
      await _say(section ? saySectionEndCancelled : sayEndCancelled);
      _set(ExamPhase.idle, _readyText);
      return true;
    }
    if (s.settings.examReadAtEnd) {
      final choice = await _review(ending: true, section: section);
      if (choice == null) {
        _set(ExamPhase.idle, 'Durduruldu.');
        return true;
      }
      if (choice == 'continue') {
        _set(ExamPhase.idle, _readyText);
        return true;
      }
    }
    if (section && session.section > 0) {
      await _completeSection();
    } else {
      await _completeTest('');
    }
    return true;
  }

  Future<void> _completeSection() async {
    final section = session.section;
    final plan = session.sectionPlan;
    final (missing, _) = session.unanswered;
    if (section >= plan.length) {
      // son bölüm: soru sormadan test tamamlanır
      await _completeTest(plan.length > 1 ? '$sayAllSectionsDone ' : '');
      return;
    }
    final answer = await _askUser(
      'next_section',
      '${sectionCompleted(section, session.answers.length, missing)} ${askNextSection(section + 1)}',
      askNextSectionAgain(section + 1),
      const ['yes', 'no'],
    );
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    if (answer == 'no') {
      await _completeTest('');
      return;
    }
    if (answer == null) await _say(sayNextSectionDefault);
    if (await _advanceSection()) _set(ExamPhase.idle, _readyText);
  }

  /// Sıradaki bölüme geçer ve duyurur. Klasör açılamazsa test tamamlanır ve false döner.
  Future<bool> _advanceSection() async {
    session.nextSection();
    if (await _folder() == null && await _root() != null) {
      await _completeTest('$saySectionFolderFailed ');
      return false;
    }
    await _saveAnswersState();
    await _say(sectionStart(session.section, session.sectionQuestions));
    return true;
  }

  // ---------------------------------------------------------------- otomatik tarama (eski iPhone Sesli Kontrol: otomatik zamanlı başlatma)

  /// Otomatik tarama sürüyor (taramalar arasında beklenirken de true).
  bool auto = false;
  bool _go = false;

  /// Gün içinde geçen saniye (sınamada değiştirilir).
  int Function() secondsOfDay = () {
    final n = DateTime.now();
    return n.hour * 3600 + n.minute * 60 + n.second;
  };

  final Stopwatch _autoClock = Stopwatch()..start();
  double get _nowSeconds => _autoClock.elapsedMicroseconds / 1e6;

  /// Sınavın (bölümlü sınavda bölümün) soru sayısı; 0: belirtilmedi.
  int get _autoCount => session.section > 0 ? session.sectionQuestions : s.settings.examAutoQuestionCount;
  int get _autoFirst => session.section > 0 ? 1 : s.settings.examAutoFirstNumber;

  /// Otomatik tarama: açılış saati beklenir, "N. soruyu okutunuz" denir; soru kamerada görülünce (ya da en geç başlama saati gelince, ya da
  /// "Başla" denince) geri sayımla tarama başlar. Cevaplar okununca sıradaki tarama için yeniden beklenir; soru sayısına ulaşılınca sınav
  /// kendiliğinden tamamlanır. [sighter]: karedeki soruları bulur (yazı tanıma); null ise soru görme çalışmaz, süreyle başlanır.
  Future<bool> startAuto(
    Future<Uint8List?> Function() grab, {
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
  }) async {
    if (busy) return false;
    if (!_modelsReady()) return false;
    _cancel = false;
    error = '';
    notes.clear();
    auto = true;
    _go = false;
    try {
      await _autoRun(grab, sighter);
    } finally {
      auto = false;
    }
    _set(ExamPhase.idle, _cancel ? sayAutoStopped : _readyText);
    return true;
  }

  /// "Başla": otomatik tarama beklerken beklemeden başlatır.
  bool autoGo() {
    if (!auto) return false;
    _go = true;
    return true;
  }

  /// [seconds] kadar bekler. Dönüş: 'cancel' (durduruldu) | 'go' ("Başla" dendi) | null (süre doldu).
  Future<String?> _pause(double seconds) async {
    final end = _nowSeconds + seconds;
    while (true) {
      if (_cancel || _disposed) return 'cancel';
      if (_go) return 'go';
      final left = end - _nowSeconds;
      if (left <= 0) return null;
      await Future<void>.delayed(Duration(milliseconds: left < 0.05 ? (left * 1000).ceil() : 50));
    }
  }

  /// Ölçümlerin ve fotoğrafın yönü: yazının yönü kendiliğinden bulunuyorsa son bulunan, yoksa ayardaki.
  String _orientation() => s.settings.examAutoOrientation ? finder.current : s.settings.examImageOrientation;

  (gd.GuidanceConfig, double) _config([String? orientation]) => gd.configFor(
      glare: s.settings.examGuidanceGlare, sharpness: s.settings.examGuidanceSharpness, orientation: orientation ?? _orientation());

  imaging.EnhanceOptions _enhanceOptions() => imaging.EnhanceOptions(
      level: s.settings.examEnhancement,
      deskew: s.settings.examDeskew,
      upscale: s.settings.examUpscale,
      timestamp: s.settings.examTimestampMode,
      quality: s.settings.examJpegQuality,
      orientation: _orientation());

  /// Kameranın cümlesi: "Konumlandırma ve çekim cümlelerini söyle" kapalıysa söylenmez; durum haberleri ayrıca "Kamera ve gönderim durumunu
  /// da söyle" açıkken söylenir (eski CameraCaptureController.say).
  void _cameraSay(String text, {bool status = false}) {
    if (text.isEmpty || !s.settings.examGuidanceVoice || (status && !s.settings.examStatusNotices)) return;
    _sayAside(text);
  }

  /// Karenin yazı tanıması, yazının yönüne çevrilerek; yön kendiliğinden bulunuyorsa ve az okunduysa yan ve ters yönler denenir.
  Future<(QuestionSight?, String)> _sightOf(Uint8List jpeg, Future<QuestionSight?> Function(Uint8List jpeg) sighter) async {
    var orientation = _orientation();
    Future<QuestionSight?> read(String o) async => sighter(o == 'normal' ? jpeg : await _rotate(jpeg, o));
    var sight = await read(orientation);
    if (sight != null && s.settings.examAutoOrientation && sight.chars < imaging.enoughChars) {
      final cache = <String, QuestionSight?>{orientation: sight};
      for (final o in gd.orientations) {
        if (o != orientation) {
          try {
            cache[o] = await read(o);
          } catch (_) {
            cache[o] = null;
          }
        }
      }
      final found = finder.locate<QuestionSight>((o) => (cache[o], cache[o]?.chars ?? 0),
          sense: (v) => v?.full == null ? imaging.minSense : imaging.textSense(v!.full!.map((l) => l.$1).join(' ')));
      orientation = found.$1;
      sight = found.$2 ?? sight;
    }
    return (sight, orientation);
  }

  /// Bakılan karenin sorunu ADIYLA (eski ShotIssue.judge): bozuk kare, hareket, netlik, parlama, küçük yazı, kenar kesiği, eğik sayfa.
  Future<String?> _judge(Uint8List jpeg, QuestionSight sight, String orientation, bool still) async {
    final v = await _view(jpeg, orientation, false);
    if (v == null) return sight.issue;
    final damaged = v.block >= damagedBlockiness;
    gd.GuidanceDecision? advice;
    if (!damaged && v.metrics != null) {
      final (c, floor) = _config(orientation);
      advice = gd.decide(v.metrics!, c, floor);
      if (orientation != s.settings.examImageOrientation && gd.isHorizontal(advice.advice)) advice.advice = 'ok';
    }
    return gd.judgeShot(damaged: damaged, unreadable: sight.chars < minChars, still: still, advice: advice, tilt: sight.tilt);
  }

  Future<QuestionSight?> _look(
    Future<Uint8List?> Function() grab,
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
  ) async {
    if (sighter == null) return null;
    try {
      final jpeg = await grab();
      if (jpeg == null) return null;
      final (sight, orientation) = await _sightOf(jpeg, sighter);
      if (sight == null) return null;
      // Kamera bakışlar arasında durgun muydu (okunamayan yazının nedeni hareket mi, netlik mi)
      final m = await _measure(jpeg);
      final now = _nowSeconds;
      var still = true;
      if (m != null) {
        final prev = _lookSig;
        still = prev == null || now - _lookAt > 3 || prev.length != m.sig.length || signatureDifference(prev, m.sig) <= stillDifference;
        _lookSig = m.sig;
        _lookAt = now;
      }
      sight.issue = await _judge(jpeg, sight, orientation, still);
      return sight;
    } catch (_) {
      return null;
    }
  }

  /// Taramayı başlatacak tetiği bekler: ('question', n) | ('deadline', null) | ('unreadable', null) | ('command', null) | null (durduruldu).
  /// [missing] verilirse (son aşama) yalnız eksik sorulardan biri tetikler.
  Future<(String, int?)?> _gate(
    Future<Uint8List?> Function() grab,
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
    int ask,
    Set<int> answered,
    int limit,
    double? deadline, {
    List<int>? missing,
  }) async {
    double? unreadSince;
    var missed = 0;
    String? troubleKey;
    var troubleSeen = 0;
    var troubleSaid = 0;
    double? troubleAt;
    while (!_cancel && !_disposed) {
      if (_go) return ('command', null);
      final sight = await _look(grab, sighter);
      final now = _nowSeconds;
      if (sight != null) {
        int? number;
        if (missing != null) {
          for (final n in sight.numbers) {
            if (missing.contains(n) && (number == null || n < number)) number = n;
          }
        } else {
          number = acceptedQuestion(sight.numbers, ask, answered, limit: limit);
        }
        if (number != null) return ('question', number);
        // Beklenen soru görülmüyor ve nedeni belli (yarım görünen soru, kenar kesiği, küçük yazı): aynı neden art arda görülürse söylenir;
        // tarama başlamaz, soru yeniden beklenir
        final trouble = sightTrouble(sight.issue, sight.cut);
        if (trouble == null) {
          troubleKey = null;
          troubleSeen = 0;
        } else {
          troubleSeen = trouble.$1 == troubleKey ? troubleSeen + 1 : 1;
          troubleKey = trouble.$1;
          if (shouldSayTrouble(troubleSeen, troubleSaid, troubleAt == null ? null : now - troubleAt)) {
            await _say(trouble.$2);
            troubleSaid++;
            troubleAt = _nowSeconds;
          }
        }
        if (missing == null) {
          // Soru yapısı görünüyor ama HİÇBİR numara okunamıyor (numarası okunan eski sayfa "okunamıyor" sayılmaz)
          if (sight.looks && sight.numbers.isEmpty) {
            missed = 0;
            unreadSince ??= now;
            if (now - unreadSince >= AutoTiming.unreadSeconds) return ('unreadable', null);
          } else {
            missed++;
            if (missed >= AutoTiming.unreadResetLooks) unreadSince = null;
          }
        }
      }
      if (deadline != null && now >= deadline) return ('deadline', null);
      if (await _pause(AutoTiming.gateTick) == 'cancel') break;
    }
    return null;
  }

  /// Geri sayım (saniyede bir sayı). [watch]: görülen soru; sayım sürerken kadrajdan çıkarsa söylenir ve false döner (tarama başlamaz).
  Future<bool> _countdown(
    int seconds, {
    int? watch,
    Future<Uint8List?> Function()? grab,
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
  }) async {
    for (var k = seconds; k >= 1; k--) {
      final began = _nowSeconds;
      await _say(countWord(k));
      if (_cancel) return false;
      if (watch != null && k == 3 && grab != null) {
        final sight = await _look(grab, sighter);
        if (sight != null && !sight.numbers.contains(watch) && !sight.looks) {
          await _say(autoLost(watch));
          return false;
        }
      }
      final left = AutoTiming.gateTick - (_nowSeconds - began);
      if (left > 0) await Future<void>.delayed(Duration(milliseconds: (left * 1000).round()));
      if (_cancel) return false;
    }
    return !_cancel;
  }

  Future<void> _autoRun(
    Future<Uint8List?> Function() grab,
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
  ) async {
    final resumed = session.answers.isNotEmpty && !session.finished;
    await _beginExam();
    if (resumed) {
      await _say(autoResumeReport(session.answers.length, _autoCount, session.answers.keys.reduce((a, b) => a > b ? a : b)));
    }
    if (sighter == null) await _say(sayAutoNoReader);
    double? deadlineAt;
    var startedByCommand = false;
    if (!resumed) {
      if (s.settings.examAutoOpenEnabled) {
        final minutes = s.settings.examAutoOpenMinutes;
        final wait = momentSeconds(minutes, secondsOfDay());
        if (wait > 0) {
          _set(ExamPhase.waiting, 'Kamera açılış saati bekleniyor: ${clockText(minutes)}');
          await _say(autoWaiting(clockText(minutes)));
          final paused = await _pause(wait.toDouble());
          if (paused == 'cancel') return;
          startedByCommand = paused == 'go';
        }
      }
      if (s.settings.examAutoLatestEnabled) {
        final latest = momentSeconds(s.settings.examAutoLatestMinutes, secondsOfDay());
        deadlineAt = _nowSeconds + (latest > 0 ? latest : 0);
      }
    }
    var firstRound = true;
    var empty = 0;
    List<int>? reminded;
    while (!_cancel && !_disposed) {
      final count = _autoCount, first = _autoFirst;
      final answered = session.answers.keys.toSet();
      if (examComplete(count, nextMissing(first, answered))) {
        if (await _autoComplete()) {
          // sıradaki bölüm: 1. sorusu beklenir
          firstRound = true;
          empty = 0;
          reminded = null;
          continue;
        }
        return;
      }
      final ask = nextNew(first, answered);
      (String, int?)? trigger;
      if (startedByCommand) {
        trigger = ('command', null);
      } else if (autoClosingPhase(count, first, answered, staleScans: empty)) {
        final missing = missingBetween(first, count, answered);
        _set(ExamPhase.waiting, 'Eksik sorular bekleniyor: ${compactList(missing)}');
        await _say(autoClosing(missing, AutoTiming.missingWindow.toInt(), section: session.section > 0));
        trigger = await _gate(grab, sighter, ask, answered, count, _nowSeconds + AutoTiming.missingWindow, missing: missing);
        if (trigger != null && trigger.$1 == 'deadline') {
          await _say(autoWindowOver(section: session.section > 0));
          if (await _autoComplete()) {
            firstRound = true;
            empty = 0;
            reminded = null;
            continue;
          }
          return;
        }
      } else if (firstRound) {
        _set(ExamPhase.waiting, '$ask. sorunun kameraya gösterilmesi bekleniyor.');
        await _say(autoShow(ask));
        final prompted = _nowSeconds;
        double? deadline;
        if (deadlineAt != null) {
          deadline = deadlineAt > prompted + AutoTiming.minGap ? deadlineAt : prompted + AutoTiming.minGap;
        } else if (sighter == null) {
          deadline = prompted + AutoTiming.minGap; // yazı tanıma yok: soru görülemez, süre dolunca başlanır
        }
        trigger = await _gate(grab, sighter, ask, answered, count, deadline);
      } else if (_resendable != null) {
        // Önceki tarama cevapsız kaldı: boşluk süresince kameraya evrak gösterilirse yeni tarama başlar; gösterilmezse önceki tarama
        // yeniden gönderilir (tarama kendiliğinden başlamaz)
        _set(ExamPhase.waiting, 'Önceki tarama cevapsız: yeni tarama için evrak bekleniyor.');
        await _say(autoGapResend(AutoTiming.gapSeconds));
        trigger = await _gate(grab, sighter, ask, answered, count, _nowSeconds + AutoTiming.gapSeconds);
        if (trigger != null && (trigger.$1 == 'deadline' || trigger.$1 == 'unreadable') && !_cancel) {
          final item = _resendable;
          await _say(sayAutoResending);
          if (item != null) {
            final failure = await _sendPending(item);
            if (failure != null && !_cancel) {
              error = failure;
              await _say(failure);
            }
          }
          continue;
        }
      } else {
        final missing = missingBetween(first, missingLimit(count, answered), answered);
        _set(ExamPhase.waiting, 'Yeni tarama için $ask. soru bekleniyor.');
        final same = reminded != null && reminded.length == missing.length && reminded.every(missing.contains);
        await _say(autoGap(AutoTiming.gapSeconds, ask, same ? const [] : missing));
        reminded = missing;
        final paused = await _pause(AutoTiming.gapSeconds.toDouble());
        if (paused == 'cancel') return;
        trigger = paused == 'go'
            ? ('command', null)
            : await _gate(grab, sighter, ask, answered, count, _nowSeconds + AutoTiming.sequentialMaxWait);
      }
      startedByCommand = false;
      if (trigger == null || _cancel) return;
      final (kind, number) = trigger;
      if (kind == 'question') {
        await _say(autoSeen(number!));
        if (!await _countdown(AutoTiming.questionCountdown, watch: number, grab: grab, sighter: sighter)) {
          continue; // soru kadrajdan çıktı (ya da durduruldu): yeniden beklenir
        }
      } else if (kind == 'deadline') {
        if (firstRound) {
          await _say(autoDeadline(ask, AutoTiming.deadlineCountdown));
          if (!await _countdown(AutoTiming.deadlineCountdown)) return;
        } else if (!await _countdown(AutoTiming.questionCountdown)) {
          return;
        }
      } else if (kind == 'unreadable') {
        await _say(autoUnread(ask));
      }
      if (_cancel) return;
      firstRound = false;
      _go = false;
      final before = session.answers.keys.toSet();
      final missingBefore = missingBetween(first, missingLimit(count, before), before);
      error = '';
      await _scan(grab, sighter: sighter);
      if (_cancel) return;
      // tarama saklandıysa "yeniden denenecek" denmez: sıradaki adım cevapsız tarama penceresidir
      if (error.isNotEmpty && _resendable == null) await _say(sayAutoRetry);
      final fresh = session.answers.keys.toSet().difference(before);
      if (fresh.isNotEmpty) {
        empty = 0;
        final done = [for (final n in missingBefore) if (fresh.contains(n)) n];
        if (done.isNotEmpty) await _say(autoCompleted(done, [for (final n in missingBefore) if (!fresh.contains(n)) n]));
      } else {
        empty++;
        if (empty >= AutoTiming.emptyScanLimit(count)) {
          // Boş taramalar sonsuza dek sürmez: cevaplar baştan okunur ve tarama kapanır (sınav yarıda kalır; yeniden başlatılınca sürer)
          await _say(autoEmptyStop(empty));
          final rows = session.rows;
          if (rows.isNotEmpty && s.settings.examReadAtEnd) await _readShort(rows, AutoTiming.finalGap);
          return;
        }
      }
    }
  }

  /// Soru sayısına ulaşıldı (ya da eksikler için verilen süre doldu). Bölümlü sınavda sıradaki bölüm varsa cevaplar okunmadan ona geçilir ve
  /// true döner (tarama sürer). Yoksa bütün cevaplar baştan (numara ve şık, 1 sn arayla) okunur, sınav tamamlanır ve false döner.
  Future<bool> _autoComplete() async {
    if (session.section > 0 && session.section < session.sectionPlan.length) {
      final (missing, _) = session.unanswered;
      await _say(sectionCompleted(session.section, session.answers.length, missing));
      return _advanceSection();
    }
    var prefix = '';
    final rows = session.rows;
    if (rows.isNotEmpty && s.settings.examReadAtEnd) {
      _set(ExamPhase.reading, '${rows.length} cevap okunuyor.');
      await _say(reviewStart(rows.length, ending: true));
      await _readShort(rows, AutoTiming.finalGap);
      if (_cancel) return false;
      prefix = '${reviewReport(rows.length)} ';
    }
    if (session.section > 0 && session.sectionPlan.length > 1) prefix += '$sayAllSectionsDone ';
    await _completeTest(prefix);
    return false;
  }

  Future<void> _completeTest(String prefix) async {
    final (missing, _) = session.unanswered;
    final text = session.section > 0
        ? testCompletedSections([...session.sectionCounts, session.answers.length], session.section, missing)
        : testCompleted(session.answers.length, missing);
    session.finished = true;
    await _saveAnswersState();
    _set(ExamPhase.reading, '$prefix$text');
    await _say('$prefix$text');
    _set(ExamPhase.idle, _readyText);
  }

  Future<void> _fail(String text) async {
    error = text;
    _set(ExamPhase.idle, 'Hazır.');
    await _say(text);
  }

  /// Süren işi (tarama, gönderme, okuma) durdurur.
  Future<void> stop() async {
    _cancel = true;
    final w = _replyWaiter;
    if (w != null && !w.isCompleted) w.complete(null);
    if (busy) {
      status = 'Durduruluyor…';
      if (!_disposed) notifyListeners();
    }
    try {
      await s.stopSpeaking();
    } catch (_) {}
  }

  /// Yeni test: cevaplar silinir, soru sayacı 1'e döner (dosyalar yerinde kalır).
  Future<bool> clear() async {
    if (busy) return false;
    session.clear();
    notes.clear();
    error = '';
    scanReport = '';
    _rejected = 0;
    await _saveAnswersState();
    _set(ExamPhase.idle, 'Hazır. Yeni test.');
    return true;
  }

  Future<void> _saveAnswersState() async {
    try {
      await s.settings.setExamSession(session.encode());
    } catch (_) {}
  }

  /// Bütün cevapları baştan okur: yalnız soru numarası ve şık, cevaplar arasında 1 sn.
  Future<bool> repeat() async {
    if (busy) return false;
    final rows = session.rows;
    if (rows.isEmpty) return false;
    _cancel = false;
    await _read(rows, announceNext: false, short: true);
    return true;
  }

  String get _ready => 'Hazır. ${session.answers.length} cevap alındı; sıradaki soru ${session.expected}.';

  Future<void> _read(List<ExamRow> rows, {required bool announceNext, bool short = false}) async {
    _set(ExamPhase.reading, '${rows.length} cevap okunuyor.');
    final gap = short ? repeatGap : s.settings.examAnswerGap.toDouble();
    for (var i = 0; i < rows.length; i++) {
      if (_cancel) break;
      await _say(short ? rows[i].shortSpoken : rows[i].spoken, answer: true);
      if (i + 1 < rows.length && gap > 0 && !_cancel && s.settings.examReadAnswers) {
        await Future<void>.delayed(Duration(milliseconds: (gap * 1000).round()));
      }
    }
    if (announceNext && !_cancel) await _say('Sıradaki soru ${session.expected}.');
    _set(ExamPhase.idle, _ready);
  }

  /// Bir isteğin soru fonksiyonu. Sistem talimatına çözüm kuralları eklenir (Windows ile aynı). Yüksek düşünme
  /// düzeyiyle bir model süresinde cevap vermediyse kalan modeller olağan düzeyde ve olağan süreyle sorulur;
  /// yoksa her model için aynı uzun süre yeniden beklenirdi.
  Future<String> Function(AiModel) _asker(String system, String text, List<Uint8List> images, {Uint8List? audio, Uint8List? video}) {
    var options = s.examOptions.copyWith(onNote: (note) {
      if (!notes.contains(note)) notes.add(note);
    }).withAudio(audio).withVideo(video).freshUploads();
    return (m) async {
      try {
        // Çözüm kuralları (eski "Çözüm kurallarını gönder"; varsayılan açık)
        final full = s.settings.examSolveRules ? '$system\n\n$solveSection' : system;
        return await s.askModel(m, system: full, text: text, jpegs: images, options: options);
      } on EngineError catch (e) {
        if (e.timedOut && options.thinking == 'high') {
          final limit = options.timeout ?? usualLimit;
          options = options.copyWith(thinking: 'auto', timeout: limit < usualLimit ? limit : usualLimit);
          notes.add('Yüksek düşünme düzeyinde süresinde cevap gelmedi; sıradaki modeller olağan düzeyde soruldu.');
        }
        rethrow;
      }
    };
  }

  /// Yerel model için karenin yazı tanıması (ekran verir; sınamada taklit edilir). Yoksa yerel model kameradan gelen soruyu göremez.
  Future<QuestionSight?> Function(Uint8List jpeg)? ocrReader;

  /// Yerel model için çekilen karelerin yazısı (yazı tanıma; görüntü yönü ayarına göre çevrilerek); ardışık yarım kareler birleştirilir
  /// ([ocrJoin]). [head]: önceden verilen ortak paragrafın başı ([localPassageHead]). Yazı tanıma yoksa "" (Windows: _ocr_text).
  Future<String> _ocrText(List<Uint8List> jpegs, {String head = ''}) async {
    final reader = ocrReader;
    if (reader == null || jpegs.isEmpty) return '';
    final orientation = _orientation();
    final frames = <List<(String, double, double, double, double)>>[];
    for (final j in jpegs) {
      try {
        final sight = await reader(orientation == 'normal' ? j : await _rotate(j, orientation));
        final full = sight?.full;
        if (full != null && full.isNotEmpty) frames.add(full);
      } catch (e) {
        debugPrint('[yerel] karenin yazisi okunamadi: $e');
      }
    }
    // sözlük ve harf üçlüsü modeli (yazı tanıma düzeltmesi ve kareler arası oylama için; bir kez yüklenir)
    if (!vocabularyLoaded) {
      try {
        setVocabulary(await rootBundle.loadString('assets/ocr/sozcukler.json'));
      } catch (_) {}
    }
    if (!qualityTableLoaded) {
      try {
        setQualityTable(await rootBundle.loadString('assets/ocr/harf3.json'));
      } catch (_) {}
    }
    var text = ocrJoin(frames, perFrame: true);
    if (head.isNotEmpty && text.isNotEmpty) text = '$head\n$text';
    debugPrint('[yerel] yerel model icin okunan yazi: ${text.length} harf, ${frames.length} kare');
    return text;
  }

  /// Tek firma sırasında: cevap satırı olan ya da "soru yok" diyen cevap geçerlidir; değilse sıradaki model denenir.
  static bool _validReply(String text) => parseAnswerLines(answersPart(text)).isNotEmpty || isNoQuestion(text);

  /// Aynı anda en çok kaç fotoğraf iyileştirilir (küçük bellekli telefonda 2; bkz. [RenderQueue]).
  int get renderLimit => s.profile.lowMemory ? 2 : 4;

  /// Taramada bellek: (kalan MB — yalnız iPhone'da, iOS'un programı kapatma sınırına kalan; programın kullandığı MB). Okunamazsa null.
  Future<(int?, int?)> _memory() async {
    if (!Platform.isIOS && !Platform.isAndroid) return (null, null);
    try {
      final status = await SystemChannel.deviceStatus().timeout(const Duration(seconds: 1));
      int? mb(Object? v) => v is num && v >= 0 ? v.toInt() : null;
      return (Platform.isIOS ? mb(status['availRamMb']) : null, mb(status['usedRamMb']));
    } catch (_) {
      return (null, null);
    }
  }

  bool _modelsReady() {
    // Yerel model listedeyse (kapalı değilse) öteki modeller girilmemiş olsa da gönderilir: cevap veremezlerse yerel model cevaplar
    // (Windows'ta bu denetim yok; anahtar hatasında yerel modele geçilir).
    if (s.activeModels(AiScope.sinav).isNotEmpty || s.localMode != 'off') return true;
    error = s.examRace
        ? 'Çoklu modda hiç işaretli model yok. Ayarlar > Yapay zeka bölümünde firmanın anahtarını girip en az bir '
            'modeli "Sınav" için işaretleyin (internetteki yapay zeka açık olmalı).'
        : 'Seçili yapay zekanın anahtarı (Modal\'da adresi) ya da modeli girilmemiş. Ayarlar > Yapay zeka bölümünde '
            'firmanın başlığını açıp girin (internetteki yapay zeka açık olmalı).';
    _set(ExamPhase.idle, 'Hazır.');
    return false;
  }

  /// Kamera taraması: [grab] her çağrıda bir kare (JPEG) verir. Süre dolunca kareler seçilir ve gönderilir.
  /// [sighter]: "Taramada süre anonsu ve sayfa denetimi" açıkken sayfada görülen soru numaralarını söylemek için (yazı tanıma; isteğe bağlı).
  Future<void> startScan(
    Future<Uint8List?> Function() grab, {
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
  }) async {
    if (busy) return;
    if (!_modelsReady()) return;
    _cancel = false;
    error = '';
    notes.clear();
    await _scan(grab, sighter: sighter);
  }

  /// "Soruyu çek": kameranın önündeki TEK soru kısa süre çekilir ve yalnız o soru cevaplanır (kenarlardaki komşu sorular yok sayılır).
  /// [sighter]: "Tek soru çekiminde sesle konumlandırma" açıkken kadrajı tarif etmek için (yazı tanıma; isteğe bağlı).
  Future<void> startCapture(Future<Uint8List?> Function() grab, {Future<QuestionSight?> Function(Uint8List jpeg)? sighter}) async {
    if (busy) return;
    if (!_modelsReady()) return;
    _cancel = false;
    error = '';
    notes.clear();
    await _scan(grab, sighter: sighter, single: true);
  }

  /// "Deneme çekimi" (eski captureTrial): gerçek taramanın aynısı bir tarama süresi çekilir; ayrıca saniyede sekiz karelik video yazılır.
  /// Hiçbir şey yapay zekaya gönderilmez: video, PDF ve rapor kayıt klasöründeki Deneme klasörüne yazılır, sonuç sesle söylenir.
  /// [grab] null: kamera hazır değil.
  Future<bool> startTrial(Future<Uint8List?> Function()? grab, {Future<QuestionSight?> Function(Uint8List jpeg)? sighter}) async {
    if (grab == null) return _inform(() async => sayTrialNotReady);
    if (_trialRunning) return _inform(() async => sayTrialBusy);
    if (busy) return false;
    _cancel = false;
    error = '';
    notes.clear();
    _trialRunning = true;
    try {
      await _scan(grab, sighter: sighter, trial: true);
    } finally {
      _trialRunning = false;
    }
    return true;
  }

  /// "Paragrafı çek": ortak paragraf kamerayla çekilir, hangi sorulara ait olduğu sorulur; sonraki sorularla birlikte gider.
  Future<void> startPassageCapture(Future<Uint8List?> Function() grab) async {
    if (busy) return;
    _cancel = false;
    error = '';
    notes.clear();
    await _scan(grab, single: true, passageShot: true);
  }

  /// "Kadraj kontrolü": kameranın o anki görüntüsüne kısa bir bakış (eski checkView): yazı okunuyor mu, bulanık mı; toplu çekimde sesli
  /// konumlandırma açıksa kadrajın tarifi de. [grab] null: kamera yok; [sighter] null: yazı tanıma yok.
  Future<bool> viewCheck({Future<Uint8List?> Function()? grab, Future<QuestionSight?> Function(Uint8List jpeg)? sighter}) {
    return _inform(() async {
      if (grab == null) return sayViewNoFrames;
      Uint8List? jpeg;
      try {
        jpeg = await grab();
      } catch (_) {}
      if (jpeg == null) return sayViewNoFrames;
      if (sighter == null) return sayViewNoOcr;
      QuestionSight? sight;
      var orientation = _orientation();
      try {
        final r = await _sightOf(jpeg, sighter);
        sight = r.$1;
        orientation = r.$2;
      } catch (_) {}
      if (sight == null) return sayViewNoOcr;
      final m = await _measure(jpeg);
      String? framing;
      var correction = false;
      if (s.settings.examSeriesGuidance && sight.chars >= viewMinChars) {
        try {
          final v = await _view(jpeg, orientation, s.settings.examGuidancePageEdges);
          final metrics = v?.metrics;
          if (metrics != null) {
            if (s.settings.examGuidancePageEdges && metrics.hasText) metrics.edges = v!.edges;
            fr.ViewLines? lines;
            final full = sight.full;
            if (full != null) {
              var w = v!.width, h = v.height;
              if (orientation == 'right90' || orientation == 'left90') (w, h) = (h, w);
              lines = fr.makeViewLines(full, skipTop: orientation == 'normal' ? gd.skipTop : 0.0, aspect: h > 0 ? w / h : 16 / 9);
            }
            final (c, floor) = _config(orientation);
            final (kind, _) = fr.note(metrics, lines, config: c, sharpFloor: floor);
            framing = fr.describe(metrics, lines, config: c, sharpFloor: floor);
            correction = fr.isFramingCorrection(kind);
          }
        } catch (_) {}
      }
      return viewVerdict(true,
          seen: true,
          chars: sight.chars,
          question: sight.numbers.isNotEmpty || sight.looks,
          sharpness: m?.sharp,
          framing: framing,
          correction: correction);
    });
  }

  /// Tek soru çekiminden önce sesle konumlandırma (eski GuidanceEngine): kadraj her 0,25 sn ölçülür; hüküm art arda tutarsa söylenir,
  /// konum üç ölçüm uygun kalınca çekim kendiliğinden başlar. En çok 30 sn; dolunca kadrajda ne varsa çekilir. Dönüş: false = durduruldu.
  Future<bool> _guide(Future<Uint8List?> Function() grab, {bool passage = false}) async {
    if (!s.settings.examGuidance) return true;
    final orientation = _orientation();
    final (c, floor) = _config(orientation);
    final engine = gd.GuidanceEngine(config: c, sharpFloor: floor, describe: s.settings.examGuidanceDescribe);
    final edgesOn = s.settings.examGuidanceDescribe && s.settings.examGuidancePageEdges && !s.settings.examPreviewOff;
    final tracker = gd.PageEdgeTracker();
    _set(ExamPhase.scanning, passage ? sayFramingStatusPassage : sayFramingStatus);
    _cameraSay(passage ? sayCameraReadyPassage : sayCameraReady);
    final watch = Stopwatch()..start();
    double now() => watch.elapsedMicroseconds / 1e6;
    final end = now() + FramingTiming.positionSeconds;
    Float32List? prevSig;
    var movedAt = 0.0, lastAnalysis = -1.0, lastFrame = 0.0;
    while (!_cancel && !_disposed) {
      if (now() >= end) {
        _cameraSay(sayShootingForced);
        return true;
      }
      Uint8List? jpeg;
      try {
        jpeg = await grab();
      } catch (_) {}
      if (jpeg == null) {
        if (now() - lastFrame > stallSeconds) {
          _cameraSay(sayCameraLost, status: true);
          return !_cancel;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
        continue;
      }
      final t = now();
      lastFrame = t;
      final m = await _measure(jpeg);
      if (m != null) {
        if (prevSig == null || prevSig.length != m.sig.length || signatureDifference(prevSig, m.sig) > stillDifference) movedAt = t;
        prevSig = m.sig;
      }
      if (t - lastAnalysis < guideInterval) continue;
      lastAnalysis = t;
      final still = t - movedAt;
      var metrics = gd.PageMetrics();
      var damaged = false;
      if (still >= 0.2) {
        final wantEdges = edgesOn && still >= edgeStill && tracker.due(t);
        final v = await _view(jpeg, orientation, wantEdges);
        if (v != null) {
          metrics = v.metrics ?? gd.PageMetrics();
          damaged = v.block >= damagedBlockiness;
          if (wantEdges) tracker.ingest(v.edges, t);
        }
      }
      if (edgesOn && metrics.hasText && still >= edgeStill) {
        metrics.edges = tracker.current;
      } else {
        tracker.reset();
      }
      metrics.damaged = damaged;
      final out = engine.step(metrics, t, still);
      if (out.status != status) {
        status = out.status;
        if (!_disposed) notifyListeners();
      }
      if (out.speak != null) _cameraSay(out.speak!);
      if (out.capture) {
        _cameraSay(sayShooting);
        return true;
      }
    }
    return false;
  }

  /// Erken bitirme hedefi (eski seriesTargets): sınavın / bölümün soru sayısı biliniyorsa henüz cevaplanmamış soruların numaraları.
  Set<int> _seriesTargets() {
    final total = _autoCount;
    if (total <= 0) return {};
    final first = _autoFirst;
    if (first > total) return {};
    final done = session.answers.keys.toSet();
    return {for (var n = first; n <= total; n++) if (!done.contains(n)) n};
  }

  /// Kamerayla çekilen ortak paragrafın kareleri (dosyası silinmiş olan atlanır).
  Future<List<Uint8List>> _passageImages() async {
    final out = <Uint8List>[];
    for (final path in session.passageJpegs) {
      try {
        out.add(await File(path).readAsBytes());
      } catch (_) {}
    }
    return out;
  }

  /// Tek tarama (otomatik taramada art arda çağrılır). [single]: tek soru çekimi.
  /// Çekim başarılı olunca ana ekrandaki "Son fotoğraf" için küçük resim ve bilgi saklanır (eski: rememberShot).
  /// "Son fotoğrafı ana ekranda gösterme" açıksa saklanmaz, eskisi silinir.
  void _rememberShot(Uint8List jpeg, int frames, {bool video = false}) {
    if (s.settings.examLastShotOff) {
      clearLastShot();
      return;
    }
    final thumb = thumbnailJpeg(jpeg, side: lastShotSide);
    if (thumb == null) return;
    lastShot = thumb;
    lastShotInfo = lastShotLine(_clock(), jpeg.length, frames: frames, video: video);
    lastShotId++;
    if (!_disposed) notifyListeners();
  }

  void clearLastShot() {
    lastShot = null;
    lastShotInfo = '';
    if (!_disposed) notifyListeners();
  }

  Future<void> _scan(
    Future<Uint8List?> Function() grab, {
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
    bool single = false,
    bool passageShot = false,
    bool trial = false,
  }) async {
    if (!trial) await _beginExam();
    final seconds = single ? s.settings.examCaptureSeconds : s.settings.examScanSeconds, rate = s.settings.examScanRate;
    if (single && !await _guide(grab, passage: passageShot)) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    final collector = ScanCollector(seconds.toDouble(), rate: rate);
    final enhance = _enhanceOptions();
    final scanOrientation = _orientation();
    final guidedScan = s.settings.examSeriesGuidance && !single;
    final tracker = guidedScan && s.settings.examMotionTracking ? gd.MotionTracker((a, b) => shiftBetween(a as Uint8List, b as Uint8List)) : null;
    // Fotoğraf PDF'e girmeden iyileştirilir (saat yazısı, gürültü, keskinlik, yön; arka planda, aynı anda en çok [renderLimit] iş)
    final renders = enhance.isIdentity ? null : RenderQueue(renderLimit, (jpeg) => _render(jpeg, enhance));
    collector.onClose = (shot) {
      // kadraj ölçüsü ve hareket takibi
      renders?.add(shot);
      tracker?.offer(shot.thumb, shot.time);
      if (guidedScan && shot.valid) {
        unawaited(_view(shot.jpeg, scanOrientation, false).then((v) {
          final metrics = v?.metrics;
          if (metrics == null) return;
          final (c, floor) = _config(scanOrientation);
          final d = gd.decide(metrics, c, floor);
          if (scanOrientation != s.settings.examImageOrientation && gd.isHorizontal(d.advice)) d.advice = 'ok';
          shot.advice = d;
        }).catchError((_) {}));
      }
    };
    scanLeft = seconds;
    if (passageShot) {
      _set(ExamPhase.scanning, 'Ortak paragraf çekiliyor: paragrafı görüntünün ortasında tutun.');
      await _say(passageCaptureStarted(seconds));
    } else if (single) {
      _set(ExamPhase.scanning, 'Soru çekiliyor: soruyu görüntünün ortasında tutun.');
      await _say(captureStarted(seconds));
    } else if (trial) {
      _set(ExamPhase.scanning, 'Deneme çekimi sürüyor: sayfaları gerçek çekimdeki gibi gösterin.');
      await _say(trialIntro(seconds));
    } else {
      _set(ExamPhase.scanning, 'Tarama sürüyor: kamerayı sayfaların üzerinde yavaşça gezdirin.');
      await _say('Tarama başladı. $seconds saniye.');
    }
    final cues = [for (final c in scanCues) if (c < seconds) c];
    final counting = single && s.settings.examCountdown && s.settings.examGuidanceVoice;
    var nextCount = 1;
    final looks = <(double, double?)>[];
    final framesPieces = <List<fr.QuestionPiece>>[];
    var slowDownAt = -1000.0;
    final targets = guidedScan && !trial ? _seriesTargets() : <int>{};
    // Deneme çekimi: her bakışın harf sayısı ve görülen numaraları; videonun kareleri (saniyede sekiz) Deneme klasörüne yazılır
    final trialLooks = <(int, Set<int>)>[];
    Directory? trialDir;
    final trialPaths = <String>[];
    final trialWrites = <Future<void>>[];
    var trialLast = -1000.0;
    if (trial) {
      final base = await _folder();
      if (base != null) {
        final n = DateTime.now();
        trialDir = Directory('${base.path}/Deneme/${n.year}${_two(n.month)}${_two(n.day)}_${_clock('')}');
        try {
          await trialDir.create(recursive: true);
        } catch (_) {
          trialDir = null;
        }
      }
    }
    final lookEvery = s.settings.examAccurateReading ? 0.5 : 1.0;
    final watch = Stopwatch()..start();
    double now() => watch.elapsedMicroseconds / 1e6;
    var lastFrame = now();
    // Süre anonsu ve sayfa denetimi (ayar): her 10 saniyede geçen süre söylenir; her 30 saniyenin (bir sayfalık tarama) sonunda o sayfanın
    // karelerine bakılır: iyiyse "… sayfa tamam", kötüyse nedeni söylenir ve o sayfa için bir kez 30 saniye daha verilir.
    final guided = s.settings.examSeriesGuidance && !single;
    var nextSlot = SeriesTiming.slotSeconds;
    var page = 1;
    var pageStart = 0.0;
    var retried = false;
    var looked = -1.0;
    var counts = <int, int>{};
    var memoryAt = 0.0;
    var memoryLow = false;
    while (!_cancel) {
      final t = now();
      // Bellek: birkaç saniyede bir günlüğe yazılır; iOS'un programı kapatma sınırına çok yaklaşılırsa tarama erken biter (alınan kareler
      // gönderilir). Okunamazsa (sınamada, eski telefonda) bir şey yapılmaz.
      if (t - memoryAt >= memoryEvery) {
        memoryAt = t;
        final (free, used) = await _memory();
        debugPrint('[bellek] tarama ${collector.elapsed(t).round()} sn: ${collector.shots.length} kare, '
            '${renders == null ? 'iyileştirme yok' : 'iyileştirme ${renders.running} sürüyor, ${renders.waiting} sırada'}'
            '${used == null ? '' : ', program $used MB'}${free == null ? '' : ', kalan $free MB'}');
        if (free != null && free < memoryFloorMb && collector.start != null) {
          memoryLow = true;
          debugPrint('[bellek] kalan bellek $free MB: tarama erken bitiriliyor');
          break;
        }
      }
      final total = collector.seconds;
      final elapsed = collector.elapsed(t);
      final left = (total - elapsed).round().clamp(0, total.round()).toInt();
      if (left != scanLeft) {
        scanLeft = left;
        if (!_disposed) notifyListeners();
      }
      if (counting && collector.start != null && elapsed >= nextCount - 1 && nextCount <= seconds) {
        _sayAside('${seconds - nextCount + 1}');
        nextCount++;
      }
      if (guided) {
        gd.MotionSummary? motion(double a, double b) => tracker?.summary(a, b);
        if (elapsed >= pageStart + SeriesTiming.reviewSeconds) {
          final q = pageReport(collector.shots, pageStart, pageStart + SeriesTiming.reviewSeconds, looks: looks);
          final bad = pageIsBad(q.valid, q.damaged, q.blurry);
          final seen = confirmedNumbers(counts);
          final mo = motion(pageStart, pageStart + SeriesTiming.reviewSeconds);
          final fast = mo?.isFast ?? false;
          pageStart += SeriesTiming.reviewSeconds;
          if (bad && !retried) {
            retried = true;
            collector.seconds += SeriesTiming.reviewSeconds; // bu sayfa için bir kez daha süre
            unawaited(_say(reviewQualityText(page, valid: q.valid, damaged: q.damaged, blurry: q.blurry, issues: q.issues, fast: fast)));
          } else {
            if (total - elapsed > 3) {
              // son sayfadan sonra "sonraki sayfaya geçin" denmez
              final hint = bad ? null : gd.mainHint(q.issues, q.valid);
              final main = bad ? gd.mainFaults(q.issues) : null;
              var text = nextPageText(page,
                  good: !bad, seen: solidRuns(seen), barelyMoved: mo?.barelyMoved ?? false, hint: hint, fault: main?.$1);
              if (isRough(q.valid, q.damaged, q.blurry, q.dirty) && elapsed - slowDownAt >= slowDownEvery) {
                slowDownAt = elapsed;
                text += ' ${roughText(fast)}';
              }
              unawaited(_say(text));
            }
            page++;
            retried = false;
            counts = <int, int>{};
          }
          final after = (elapsed ~/ SeriesTiming.slotSeconds + 1) * SeriesTiming.slotSeconds;
          if (after > nextSlot) nextSlot = after;
        } else if (elapsed >= nextSlot) {
          // Dilim bitti: beklenen soruların hepsi şıklarıyla görüldüyse süre beklenmez (eski erken bitirme)
          if (targets.isNotEmpty && nextSlot >= earlyFinishAfter && total - elapsed > 2) {
            final rest = fr.unseen(targets, fr.makeCoverage(framesPieces));
            if (rest.isEmpty) break;
          }
          if (total - elapsed > 2) {
            var cue = slotText(nextSlot);
            final from = elapsed - SeriesTiming.slotSeconds < 0 ? 0.0 : elapsed - SeriesTiming.slotSeconds;
            final recent = pageReport(collector.shots, from, elapsed, looks: looks);
            if (isRough(recent.valid, recent.damaged, recent.blurry, recent.dirty) && elapsed - slowDownAt >= slowDownEvery) {
              slowDownAt = elapsed;
              cue += ' ${roughText(motion(from, elapsed)?.isFast ?? false)}';
            }
            unawaited(_say(cue));
          }
          nextSlot += SeriesTiming.slotSeconds;
        }
      } else if (cues.isNotEmpty && left <= cues.first) {
        cues.removeAt(0);
        unawaited(_say('$left saniye.'));
      }
      if (t - lastFrame > stallSeconds || t > collector.seconds + scanGrace + stallSeconds) {
        if (t - lastFrame > stallSeconds) _cameraSay(sayCameraLost, status: true);
        break;
      }
      Uint8List? jpeg;
      try {
        jpeg = await grab();
      } catch (_) {
        jpeg = null;
      }
      if (jpeg == null) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        continue;
      }
      final taken = now();
      final m = await _measure(jpeg);
      if (m == null) continue;
      lastFrame = taken;
      if (trialDir != null && taken - trialLast >= 1 / vid.trialFps - 1e-6) {
        trialLast = taken;
        final path = '${trialDir.path}/kare_${trialPaths.length.toString().padLeft(5, '0')}.jpg';
        trialPaths.add(path);
        final shot = jpeg;
        trialWrites.add(() async {
          final upright = scanOrientation == 'normal' ? shot : await _rotate(shot, scanOrientation);
          await File(path).writeAsBytes(upright);
        }()
            .catchError((Object _) {}));
      }
      if (trial && !guided && sighter != null && taken - looked >= lookEvery) {
        looked = taken;
        try {
          final (sight, _) = await _sightOf(jpeg, sighter);
          if (sight != null) {
            trialLooks.add((sight.chars, {...sight.numbers}));
            looks.add((collector.elapsed(taken), sight.tilt));
          }
        } catch (_) {}
      }
      if (guided && sighter != null && taken - looked >= lookEvery) {
        // bakış (saniyede bir ya da iki): görülen soru numaraları, yazı eğimi, soru parçaları (erken bitirme ve kapsam)
        looked = taken;
        try {
          final (sight, _) = await _sightOf(jpeg, sighter);
          if (sight != null) {
            if (trial) trialLooks.add((sight.chars, {...sight.numbers}));
            for (final n in sight.numbers) {
              counts[n] = (counts[n] ?? 0) + 1;
            }
            final rel = collector.elapsed(taken);
            looks.add((rel, sight.tilt));
            final full = sight.full;
            if (full != null && m.block < damagedBlockiness && sight.chars >= fr.readableChars) {
              framesPieces.add(fr.pieces([for (final l in full) SpotLine(l.$1, l.$3, (l.$2 + l.$4) / 2, l.$2, l.$4)]));
            }
          }
        } catch (_) {}
      }
      if (!collector.add(jpeg, m, taken)) break; // süre doldu
    }
    scanLeft = 0;
    await Future.wait(trialWrites);
    if (_cancel) {
      renders?.drop();
      await _dropFiles(trialPaths);
      _set(ExamPhase.idle, 'Tarama durduruldu.');
      return;
    }
    final shots = collector.finish();
    renders?.hold();
    if (memoryLow) await _say(sayScanMemoryLow);
    // Yalnız kullanılacak karelerin iyileştirmesi beklenir (kalanlar hiç yapılmaz)
    Future<void> settle(Iterable<Shot> used) => renders?.settle(used) ?? Future<void>.value();
    if (trial) {
      await _finishTrial(shots, collector, rate, looks, trialLooks, trialDir, trialPaths, settle: settle);
      return;
    }
    // Çekimden sonra internete dönüş (iPhone kestirmeleri; eski returnToInternet): ekran verir, yoksa bir şey yapılmaz
    final back = afterCamera;
    if (back != null && shots.isNotEmpty) {
      try {
        await back();
      } catch (_) {}
      if (_cancel) {
        _set(ExamPhase.idle, 'Tarama durduruldu.');
        return;
      }
    }
    _scanIncomplete = framesPieces.isEmpty ? [] : fr.makeCoverage(framesPieces).incomplete;
    if (shots.isEmpty) {
      await _fail('Taramada hiç kare alınamadı. Kamera görüntüsünü denetleyin.');
      return;
    }
    if (passageShot) {
      // Ortak paragraf: en net kareler saklanır (yapay zekaya şimdi gitmez; sonraki sorularla birlikte gider)
      final stamp = _clock('');
      final paths = <String>[];
      final dir = await _folder();
      final chosen = bestShots(shots, passagePages);
      await settle(chosen);
      final best = [for (final x in chosen) x.jpeg];
      for (var k = 0; dir != null && k < best.length; k++) {
        final name = await _write('paragraf_${stamp}_${k + 1}.jpg', best[k]);
        if (name != null) paths.add('${dir.path}/$name');
      }
      if (paths.isEmpty) {
        await _fail('Paragraf kareleri kaydedilemedi.');
        return;
      }
      await _passageTargets(sayPassageTakenCamera, '', paths);
      return;
    }
    _set(ExamPhase.preparing, 'Kareler seçiliyor ve PDF hazırlanıyor…');
    _gapNotices();
    // Gönderilmeyecek kadar kötü tarama yapay zekaya gitmez, yeniden tarama istenir; art arda
    // [maxRejected] kezden sonra tarama yine de gönderilir (kural yanılıyorsa kullanıcı kilitlenmesin).
    final verdict = unsendable(shots);
    if (verdict.bad && _rejected < maxRejected) {
      _rejected++;
      final pdf = jpegsToPdf([for (final x in shots) x.jpeg], title: 'Tarama');
      final name = pdf == null ? null : await _write('gonderilmeyen_${_clock('')}.pdf', pdf);
      scanReport = '${collector.seen} kare ölçüldü (${collector.damaged} bozuk); seçilen ${shots.length} karenin '
          '${verdict.empty} tanesinde net görüntü yok: tarama GÖNDERİLMEDİ${name == null ? '' : ' ($name)'}';
      await _fail(rejectedText);
      return;
    }
    _rejected = 0;
    final sent = s.settings.examSentPerSecond;
    final sel = selectShots(shots, rate, thinFrames: s.settings.examThinFrames, sent: sent);
    await settle([...sel.shots, ...bestShots(shots, 4)]);
    final images = [for (final x in sel.shots) x.jpeg];
    final pdf = jpegsToPdf(images, title: 'Tarama');
    final r = sel.report;
    scanReport = '${collector.seen} kare ölçüldü (${collector.damaged} bozuk); ${r.pages} kare seçildi (${r.damaged} bozuk, '
        '${r.blurry} bulanık, ${r.repeats} tekrar çıkarıldı; saniyede $sent kare ayarıyla ${r.perSecond} kare gönderilmiyor, '
        'kamera hızlı kaydığı için ${r.moved} kare fazladan gidiyor)'
        '${pdf == null ? '' : '; PDF ${(pdf.length / 1e6).toStringAsFixed(1)} MB'}';
    if (pdf != null) await _write('tarama_${_clock('')}.pdf', pdf);
    _rememberShot(bestJpegs(shots, 1).first, sel.labels.length, video: single && s.settings.examVideoToGemini);
    if (single) {
      await _say(verdict.bad ? forcedText : sayCaptureSending);
      // Kamerayla çekilen ortak paragrafın kareleri sorunun karelerinden önce gider
      final lead = session.hasPassage ? await _passageImages() : const <Uint8List>[];
      final passage = !session.hasPassage
          ? ''
          : lead.isNotEmpty
              ? passagePagesForCapture(lead.length, session.passageAll)
              : (session.passageText.isEmpty ? '' : passageForCapture(session.passageText, session.passageAll));
      // yerel model: önceden çekilen / verilen ortak paragraf, sorunun karelerinin önüne aralık satırıyla eklenir
      final head = !session.hasPassage ? '' : localPassageHead(session.passageAll, lead.isNotEmpty ? '' : session.passageText);
      // Soru videosu (eski videoToGemini): her yarım saniyenin en net karesinden saniyede iki karelik video; sığarsa fotoğraflarla gider
      Uint8List? clip;
      if (s.settings.examVideoToGemini) clip = await _questionVideo(shots, [...lead, ...images]);
      final sentOk = await _sendScan(
        [...lead, ...images],
        'capture',
        captureText(session.expected, sel.labels.length, extra: s.settings.examExtraInstruction, passage: passage, video: clip != null),
        'soru',
        video: clip,
        plain: clip == null ? null : captureText(session.expected, sel.labels.length, extra: s.settings.examExtraInstruction, passage: passage),
        localText: () => _ocrText([...lead, ...spreadJpegs(shots, 4)], head: head),
      );
      session.passageAnswered(_lastNumbers);
      await _saveAnswersState();
      if (!_disposed) notifyListeners();
      if (sentOk) await _drainPending();
      return;
    }
    await _say(verdict.bad ? forcedText : 'Tarama bitti. Gönderiliyor.');
    final text = pageText(session.expected, sel.labels.length, sel.labels, extra: s.settings.examExtraInstruction);
    final sentPage = await _sendScan(images, 'page', text, 'kamera', localText: () => _ocrText(spreadJpegs(shots, 6)));
    // Sayfanın cevaplarından sonra: aradaki atlanan sorular ve taramada tam görülmeyen sorular (eski pageMissingNote)
    if (sentPage && !_cancel) {
      final note = pageNote([..._lastNumbers]..sort(), _scanIncomplete, auto: auto);
      if (note.isNotEmpty) await _say(note);
    }
    if (sentPage) await _drainPending();
  }

  /// Soru PDF'ini gönderir. Belge az sayfalı parçalar hâlinde gider (bir istekte az soru olunca model
  /// her soruyu daha dikkatli çözer); parçaların [pdfParallel] tanesi aynı anda sorulur, cevaplar
  /// belge sırasıyla işlenir. Sayfalar modele görüntü + (varsa) metin olarak verilir.
  Future<void> sendPdf(String path, {String name = ''}) async {
    if (busy) return;
    if (!_modelsReady()) return;
    _cancel = false;
    error = '';
    notes.clear();
    await _beginExam();
    _set(ExamPhase.preparing, 'PDF okunuyor: $name');
    _gapNotices();
    final List<PdfPageShot> pages;
    try {
      pages = await _pdfReader(
        path,
        onPage: (done, total) => _set(ExamPhase.preparing, 'PDF okunuyor: $name ($done/$total sayfa)'),
        cancelled: () => _cancel,
      );
    } catch (e) {
      await _fail('Seçilen dosya PDF olarak okunamadı: $name');
      return;
    }
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    if (pages.isEmpty) {
      await _fail('PDF\'te okunabilir sayfa yok: $name');
      return;
    }
    final total = pages.length;
    final per = s.settings.examPdfPages < 1 ? total : s.settings.examPdfPages;
    final parts = <(int, int)>[for (var a = 0; a < total; a += per) (a + 1, a + per > total ? total : a + per)];
    final count = parts.length;
    await _say('PDF gönderiliyor.');
    final firstNumber = session.expected;
    final extra = s.settings.examExtraInstruction;
    var stopAll = false;
    String waiting(int done) => count == 1
        ? 'Yapay zekaya gönderildi, cevap bekleniyor…'
        : 'Yapay zekaya $count parça hâlinde gönderildi, cevap bekleniyor… ($done/$count parça tamam)';

    Future<RaceAnswer?> ask(int i) async {
      if (_cancel || stopAll) return null;
      final (first, last) = parts[i];
      final chunk = pages.sublist(first - 1, last);
      // Sıradaki soru ipucu yalnız ilk parçada bilinir; sonraki parçalarda numara belgeden okunur.
      var text = docText(i == 0 ? firstNumber : null, name: name, extra: extra, pages: (first, last, total));
      final written = [for (final p in chunk) if (p.text.isNotEmpty) p.text].join('\n\n');
      if (written.isNotEmpty) text += '\n\nPDF metni:\n$written';
      final images = [for (final p in chunk) p.jpeg];
      // Yerel model PDF'in yazı katmanını çözer (yazısız, taranmış sayfaları göremez)
      final local = s.localMode != 'off';
      return s.solveSinav(
        _asker(docSystem, text, images),
        valid: _validReply,
        reread: false,
        cancelled: () => _cancel || stopAll,
        localText: local ? () async => written : null,
        expected: local && i == 0 ? firstNumber : null,
      );
    }

    _set(ExamPhase.sending, waiting(0));
    _progressNotices();
    // Parçalar sırayla başlatılır; aynı anda en çok [pdfParallel] istek sürer.
    final futures = List<Future<RaceAnswer?>?>.filled(count, null);
    var started = 0;
    void startMore(int doneCount) {
      while (started < count && started - doneCount < pdfParallel) {
        final f = ask(started);
        f.ignore();
        futures[started] = f;
        started++;
      }
    }

    final rows = <ExamRow>[];
    final localSays = <String>[]; // "son sırada": yerel modelin farklı dediği sorular
    Object? lastError;
    for (var i = 0; i < count; i++) {
      startMore(i);
      final (first, last) = parts[i];
      RaceAnswer? reply;
      try {
        reply = await futures[i]!;
      } catch (e) {
        if (_cancel) break;
        lastError = e;
        final message = e is EngineError ? e.message : '$e';
        if (count == 1 || (e is EngineError && (e.status == 401 || e.status == 403))) {
          stopAll = true;
          await _fail(message);
          return;
        }
        notes.add('Sayfa $first-$last cevaplanamadı: $message');
        _set(ExamPhase.sending, waiting(i + 1));
        continue;
      }
      if (reply == null || _cancel) break;
      for (final note in reply.notes) {
        if (!notes.contains(note)) notes.add(note);
      }
      if (reply.localSay.isNotEmpty) localSays.add(reply.localSay);
      final items = parseAnswerLines(answersPart(reply.text));
      if (items.isNotEmpty) {
        rows.addAll(session.record(items, origin: 'pdf', model: reply.model.label, time: _clock()));
        _takeNotes();
        await _saveAnswers();
      }
      _set(ExamPhase.sending, waiting(i + 1));
    }
    stopAll = true;
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    if (rows.isEmpty) {
      if (lastError != null) {
        await _fail(lastError is EngineError ? lastError.message : 'Yapay zeka cevap vermedi: $lastError');
        return;
      }
      _set(ExamPhase.idle, 'Gönderilen belgede soru bulunamadı.');
      await _say('Soru bulunamadı.');
      return;
    }
    if (localSays.isEmpty) {
      await _read(rows, announceNext: true);
      return;
    }
    await _read(rows, announceNext: false);
    for (final text in localSays) {
      if (!_cancel) await _say(text);
    }
    if (!_cancel) await _say('Sıradaki soru ${session.expected}.');
  }

  /// Kareleri Sınav için işaretli modellere AYNI ANDA sorar: ilk gelen cevap kaydedilir ve okunur;
  /// üstünlük sırası daha yüksek model sonradan cevap verirse (ayara göre) cevap yenilenir ve yeniden okunur.
  /// Dönüş: gönderim başarısızsa hata cümlesi, değilse null. [quietFail]: hata söylenmez, çağıran ele alır (tarama saklanır).
  Future<String?> _ask(List<Uint8List> images, String system, String text, String origin,
      {Uint8List? audio, bool quietFail = false, Uint8List? video, Future<String?> Function()? localText}) async {
    final models = s.activeModels(AiScope.sinav);
    final megabytes = images.isEmpty ? 'okunan soru' : '${(images.fold<int>(0, (a, b) => a + b.length) / 1e6).toStringAsFixed(1)} MB';
    _lastNumbers = [];
    _set(
      ExamPhase.sending,
      s.examRace && models.length > 1
          ? '${models.length} modele aynı anda gönderildi ($megabytes), cevaplar bekleniyor…'
          : 'Yapay zekaya gönderildi ($megabytes), cevap bekleniyor…',
    );
    _progressNotices();
    var streamed = false;
    var found = false;
    var reading = Future<void>.value();
    var saving = Future<void>.value();
    final local = localText != null && s.localMode != 'off';
    var localSay = '';
    void takeNotes(RaceAnswer answer) {
      for (final note in answer.notes) {
        if (!notes.contains(note)) notes.add(note);
      }
    }

    try {
      final result = await s.solveSinav(
        _asker(system, text, images, audio: audio, video: video),
        valid: _validReply,
        cancelled: () => _cancel,
        localText: local ? localText : null,
        expected: local ? session.expected : null,
        onAnswer: (answer, {required bool first, required bool speak}) {
          if (_cancel) return;
          streamed = true;
          takeNotes(answer);
          final items = parseAnswerLines(answersPart(answer.text));
          if (items.isEmpty) return;
          found = true;
          // cevaplar gelmeye başladı: "cevap bekleniyor" uyarıları susar
          _noticeTimer?.cancel();
          _noticeTimer = null;
          final rows = session.record(items, origin: origin, model: answer.model.label, time: _clock());
          _lastNumbers = [for (final r in rows) r.number];
          _takeNotes();
          saving = saving.then((_) => _saveAnswers());
          if (speak) reading = reading.then((_) => _read(rows, announceNext: false));
          if (!_disposed) notifyListeners();
        },
      );
      takeNotes(result);
      localSay = result.localSay;
    } catch (e) {
      await reading;
      if (_cancel) {
        _set(ExamPhase.idle, 'Durduruldu.');
        return null;
      }
      if (!streamed) {
        final message = e is EngineError ? e.message : 'Yapay zeka cevap vermedi: $e';
        if (!quietFail) await _fail(message);
        return message;
      }
    }
    await reading;
    await saving;
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return null;
    }
    if (!found) {
      _set(ExamPhase.idle, 'Gönderilen görüntülerde soru bulunamadı.');
      await _say('Soru bulunamadı.');
      return null;
    }
    // "Son sırada": yerel modelin farklı dediği sorular
    if (localSay.isNotEmpty && !_cancel) await _say(localSay);
    await _say('Sıradaki soru ${session.expected}.');
    _set(ExamPhase.idle, _readyText);
    return null;
  }

  // ---------------------------------------------------------------- cevapsız kalan tarama: saklama ve yeniden gönderme
  /// Bu açılışta kendiliğinden yeniden denenmiş taramalar (ilk kare dosyasının yolu).
  final Set<String> _retried = {};

  /// Taramayı gönderir. Gönderilemezse (internet yok, model cevap vermedi) kareleri saklanır ve hata, saklandığı bilgisiyle söylenir.
  /// Dönüş: gönderim başarılı mı.
  /// [video]: soru videosu (yalnız bu gönderimde; saklanan tarama videosuz [plain] metniyle yeniden gönderilir).
  Future<bool> _sendScan(List<Uint8List> images, String kind, String text, String origin,
      {Uint8List? video, String? plain, Future<String?> Function()? localText}) async {
    final failure =
        await _ask(images, kind == 'capture' ? captureSystem : pageSystem, text, origin, quietFail: true, video: video, localText: localText);
    if (failure != null && plain != null) text = plain;
    if (failure == null) return !_cancel;
    if (s.localAlone) {
      // Yalnız yerel model soruldu: saklamak ("internet gelince gönderilecek") bir şey kazandırmaz; yerel modelin nedeni söylenir
      await _fail(failure);
      return false;
    }
    final stamp = _clock('');
    final paths = <String>[];
    final dir = await _folder();
    if (dir != null) {
      for (var i = 0; i < images.length; i++) {
        final name = await _write('bekleyen_${stamp}_${i + 1}.jpg', images[i]);
        if (name != null) paths.add('${dir.path}/$name');
      }
    }
    if (paths.isEmpty) {
      await _fail(failure);
      return false;
    }
    session.pending.add(PendingScan(paths: paths, kind: kind, text: text, origin: origin, failures: 1));
    await _saveAnswersState();
    await _fail('${failure.trimRight()} ${scanSaved(session.pending.length)}');
    return false;
  }

  /// Soru videosu: çekimin kareleri saniyede iki kareyle MP4 olur, kayıt klasörüne de yazılır. İsteğe sığmazsa ya da yazılamazsa null.
  Future<Uint8List?> _questionVideo(List<Shot> shots, List<Uint8List> visuals) async {
    final dir = await _folder();
    if (dir == null || shots.isEmpty) return null;
    final path = '${dir.path}/soru_${_clock('')}.mp4';
    final size = await _encodeMp4(
        frames: [for (final x in shots) x.jpeg], fps: vid.videoFps, maxBitrate: vid.maxBitrate, maxSide: vid.videoMaxSide, out: path);
    if (size <= 0) {
      debugPrint('[sinav] soru videosu yazılamadı; yalnız fotoğraf gidecek');
      return null;
    }
    try {
      final clip = await File(path).readAsBytes();
      if (vid.fitsInline(clip, visuals)) return clip;
      debugPrint('[sinav] video isteğe sığmıyor (${(clip.length / 1e6).toStringAsFixed(1)} MB); yalnız fotoğraf gidecek');
    } catch (_) {}
    return null;
  }

  Future<void> _dropFiles(List<String> paths) async {
    for (final p in paths) {
      try {
        await File(p).delete();
      } catch (_) {}
    }
  }

  /// Deneme çekiminin sonu (eski SessionViewModel+Trial): video, PDF ve rapor Deneme klasörüne yazılır, teşhis sesle söylenir. Gönderim yok.
  Future<void> _finishTrial(List<Shot> shots, ScanCollector collector, int rate, List<(double, double?)> looks,
      List<(int, Set<int>)> trialLooks, Directory? folder, List<String> framePaths,
      {required Future<void> Function(Iterable<Shot> used) settle}) async {
    _set(ExamPhase.preparing, 'Deneme çekimi hazırlanıyor…');
    if (shots.isEmpty || folder == null) {
      await _dropFiles(framePaths);
      await _say(sayTrialFailed);
      _set(ExamPhase.idle, sayTrialFailed);
      return;
    }
    final sel = selectShots(shots, rate, thinFrames: s.settings.examThinFrames, sent: s.settings.examSentPerSecond);
    await settle(sel.shots);
    final pdf = jpegsToPdf([for (final x in sel.shots) x.jpeg], title: 'Deneme');
    final q = pageReport(shots, 0, collector.seconds + 1, looks: looks);
    final counts = <int, int>{};
    for (final (_, numbers) in trialLooks) {
      for (final n in numbers) {
        counts[n] = (counts[n] ?? 0) + 1;
      }
    }
    final readable = trialLooks.where((l) => l.$1 >= fr.readableChars).length;
    final diag = gd.CaptureDiagnosis(
      windows: trialLooks.length,
      readableWindows: readable,
      medianSharpness: gd.median([for (final x in shots) x.sharp]),
      numbers: confirmedNumbers(counts),
      damagedWindows: shots.where((x) => !x.valid).length,
      issues: q.issues,
      judgedFrames: q.judged,
      validFrames: q.valid,
    );
    var text = diag.report(collector.seconds.round(), collector.seen, sel.report.pages, readable);
    _set(ExamPhase.preparing, 'Deneme videosu yazılıyor…');
    final videoBytes = framePaths.isEmpty
        ? 0
        : await _encodeMp4(
            paths: framePaths, fps: vid.trialFps, maxBitrate: vid.trialMaxBitrate, maxSide: vid.trialMaxSide, out: '${folder.path}/deneme.mp4');
    await _dropFiles(framePaths);
    if (videoBytes > 0) text += '\nVideo: deneme.mp4 (${(videoBytes / 1e6).toStringAsFixed(1)} MB, saniyede ${vid.trialFps.toInt()} kare)';
    try {
      if (pdf != null) await File('${folder.path}/deneme.pdf').writeAsBytes(pdf, flush: true);
      await File('${folder.path}/rapor.txt').writeAsString('$text\n', flush: true);
    } catch (_) {
      await _say(sayTrialFailed);
      _set(ExamPhase.idle, sayTrialFailed);
      return;
    }
    scanReport = 'Deneme çekimi: ${folder.path.split('/').last}';
    debugPrint('[sinav] deneme çekimi: ${text.replaceAll('\n', ' | ')}');
    await _say(trialDone(diag.spoken));
    _set(ExamPhase.idle, 'Deneme bitti. Dosyalar: ${folder.path}');
  }

  /// Kendiliğinden yeniden gönderilebilecek ilk tarama: bu açılışta denenmemiş ve sınırı dolmamış.
  PendingScan? get _resendable {
    for (final p in session.pending) {
      if (!_retried.contains(p.paths.first) && p.failures < pendingSendAttempts) return p;
    }
    return null;
  }

  /// Saklanmış taramayı gönderir. Dönüş: hata cümlesi (başarılıysa ya da durdurulduysa null). Sınır dolduysa söylenir (tarama klasörde durur).
  Future<String?> _sendPending(PendingScan item) async {
    _retried.add(item.paths.first);
    final images = <Uint8List>[];
    for (final path in item.paths) {
      try {
        images.add(await File(path).readAsBytes());
      } catch (_) {}
    }
    if (images.isEmpty) {
      session.pending.remove(item);
      await _saveAnswersState();
      return 'Bekleyen tarama dosyası bulunamadı: ${item.paths.first.split('/').last}';
    }
    final failure =
        await _ask(images, item.kind == 'capture' ? captureSystem : pageSystem, item.text, item.origin, quietFail: true);
    if (_cancel) return null;
    if (failure != null) {
      item.failures++;
      await _saveAnswersState();
      if (item.failures == pendingSendAttempts) await _say(sayCameraPendingParked);
      return failure;
    }
    session.pending.remove(item);
    await _saveAnswersState();
    return null;
  }

  /// Başarılı bir gönderimden sonra (internet var demektir): saklanmış taramalar eskiden yeniye gönderilir. Her tarama iki başarılı
  /// gönderim arasında kendiliğinden en çok bir kez denenir.
  Future<void> _drainPending() async {
    if (_cancel) return;
    _retried.clear();
    var item = _resendable;
    var announced = false;
    while (item != null && !_cancel) {
      _set(ExamPhase.sending, 'Bekleyen taramalar gönderiliyor…');
      if (!announced) {
        await _say(sayCameraPendingSending);
        announced = true;
      }
      final failure = await _sendPending(item);
      if (_cancel) return;
      if (failure != null) {
        await _fail(failure);
        return;
      }
      item = _resendable;
    }
    if (announced && !_cancel && session.pending.isEmpty) {
      _set(ExamPhase.reading, sayCameraPendingDone);
      await _say(sayCameraPendingDone);
      _set(ExamPhase.idle, _readyText);
    }
  }

  /// "Bekleyenleri gönder": saklanmış taramaların hepsi (sınırı dolmuş olanlar da) eskiden yeniye bir kez gönderilir.
  Future<bool> resend() async {
    if (busy) return false;
    _cancel = false;
    error = '';
    notes.clear();
    final items = [...session.pending];
    if (items.isEmpty) return _speakOnce(sayNothingPending);
    if (!_modelsReady()) return false;
    await _beginExam();
    _set(ExamPhase.sending, 'Bekleyen taramalar gönderiliyor…');
    await _say(pendingSending(items.length));
    for (final item in items) {
      if (_cancel) break;
      _set(ExamPhase.sending, 'Bekleyen taramalar gönderiliyor…');
      final failure = await _sendPending(item);
      if (_cancel) break;
      if (failure != null) {
        error = failure;
        _set(ExamPhase.reading, failure);
        await _say(failure);
        break;
      }
    }
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return true;
    }
    final text = session.pending.isEmpty ? sayCameraPendingDone : pendingLeft(session.pending.length);
    _set(ExamPhase.reading, text);
    await _say(text);
    _set(ExamPhase.idle, _readyText);
    return true;
  }
}
