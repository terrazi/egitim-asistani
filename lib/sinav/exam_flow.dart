/// Sınav akışı (Windows programındaki sk/flow.py ile aynı düzen): kamera taraması ->
/// kare seçimi -> yapay zeka -> cevapların kaydı (cevaplar.txt, tarama PDF'i) -> aralıklı
/// sesli okuma. Komutlar: taramayı başlat, durdur, cevapları yeniden oku, yeni test.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../app_services.dart';
import '../rag/cloud_engines.dart';
import 'exam_answers.dart';
import 'exam_frames.dart';
import 'exam_prompts.dart';
import 'exam_say.dart';
import 'exam_session.dart';
import 'exam_system.dart';
import 'jpeg_pdf.dart';
import 'pdf_pages.dart';
import 'question_spotter.dart';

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

const double scanGrace = 6.0; // süre dolduktan sonra son kare için beklenen süre
const double stallSeconds = 8.0; // bu kadar süre kare gelmezse kamera kopmuş sayılır
const List<int> scanCues = [30, 10]; // kalan süre bu saniyelere inince söylenir
const int maxRejected = 2; // art arda en çok bu kadar tarama "gönderilmeyecek kadar kötü" diye geri çevrilir
const Duration usualLimit = Duration(seconds: 150); // olağan bekleme süresi
const int pdfParallel = 3; // PDF parçalarından aynı anda en çok bu kadarı sorulur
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
  })  : _measure = measure ?? ((jpeg) => Isolate.run(() => FrameMeasure.ofJpeg(jpeg))),
        _root = root ?? _defaultRoot,
        _pdfReader = pdfReader ?? readPdfPages,
        session = ExamSession.decode(s.settings.examSession);

  final AppServices s;
  final Future<FrameMeasure?> Function(Uint8List jpeg) _measure;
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

  /// Taramanın kalan süresi (sn).
  int scanLeft = 0;

  bool _cancel = false;
  int _rejected = 0;
  bool _disposed = false;

  bool get busy => phase != ExamPhase.idle || auto;

  static Future<Directory?> _defaultRoot() async {
    try {
      return Directory('${(await getApplicationDocumentsDirectory()).path}/Sinav');
    } catch (_) {
      return null;
    }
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
  Future<void> _say(String text) async {
    if (text.isEmpty || !s.settings.examReadAnswers || _cancel) return;
    lastSaid = text;
    onSay?.call(text);
    final tts = s.tts;
    if (tts == null) return;
    _speaking++;
    try {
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
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final name = e.uri.pathSegments.where((p) => p.isNotEmpty).last;
      if (!RegExp(r'^\d{14}$').hasMatch(name)) continue;
      try {
        if (limit == null || !(await e.stat()).modified.isBefore(limit)) out.add(e);
      } catch (_) {}
    }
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
  Future<bool> changeSetting(String name, bool on) async {
    if (phase == ExamPhase.scanning || phase == ExamPhase.listening) return _inform(() async => sayCameraSettingBusy);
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
      default:
        return false;
    }
    return _inform(() async => text);
  }

  /// Adlandırılmış komut: "report:battery", "volume:50", "volume:up", "set:preview:0" (bkz. examNamedCommand).
  Future<bool> named(String name) {
    final parts = name.split(':');
    if (parts.length == 2 && parts[0] == 'report') return report(parts[1]);
    if (parts.length == 2 && parts[0] == 'volume') return changeVolume(int.tryParse(parts[1]) ?? parts[1]);
    if (parts.length == 3 && parts[0] == 'set') return changeSetting(parts[1], parts[2] == '1');
    return Future.value(false);
  }

  // ---------------------------------------------------------------- sesle soru okuma ve ortak paragraf
  /// Dinleyici (ekran verir: telefondaki konuşma tanıma); yoksa soru sesle okunamaz.
  ExamListener? listener;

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
    final (text, audio, reason) = await _listen('Dinliyorum: soruyu okuyun, bitince “Cevapla” deyin.', sayListeningNow);
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    if (reason == 'cancelled') {
      final kind = cancelKind(text) ?? 'question';
      if (kind == 'passage') {
        // "Ortak paragraf …" diye okunan paragraf vazgeçildi; soru beklenirken söylendiyse kayıtlı ortak paragraf silinir
        if (passageStartLength(text) > 0) return _passageCancelled();
        return _dropPassage();
      }
      if (kind == 'skip') {
        // "soruyu atla": okunan soru bırakılır, sıradaki soru okunur
        _set(ExamPhase.idle, 'Soru atlandı.');
        await _say(sayQuestionSkipped);
        return;
      }
      // "soruyu iptal et": okunan soru gönderilmez
      _set(ExamPhase.idle, 'Okunan soru silindi.');
      await _say(sayQuestionCancelled);
      return;
    }
    if (passageStartLength(text) > 0) return _passage(stripPassageStart(text));
    // Ses kaydı yalnız tek firma Gemini'yken gider (asıl kaynak odur); diğer firmalara yalnız dikte metni gider
    final useAudio = audio != null && s.settings.examDictationAudio && s.settings.examSolver == 'gemini' && reason != 'nospeech';
    if (text.isEmpty && !useAudio) {
      _set(ExamPhase.idle, 'Soru duyulmadı.');
      await _say(sayNoQuestionHeard);
      return;
    }
    lastHeard = text;
    final expected = session.expected;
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
    await _ask(lead, spokenSystem, spokenUserText(question, expected, hasAudio: useAudio), 'sesli', audio: useAudio ? audio : null);
    session.passageAnswered(_lastNumbers);
    await _saveAnswersState();
    if (!_disposed) notifyListeners();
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

  Future<QuestionSight?> _look(
    Future<Uint8List?> Function() grab,
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
  ) async {
    if (sighter == null) return null;
    try {
      final jpeg = await grab();
      return jpeg == null ? null : await sighter(jpeg);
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
      await _say(short ? rows[i].shortSpoken : rows[i].spoken);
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
  Future<String> Function(AiModel) _asker(String system, String text, List<Uint8List> images, {Uint8List? audio}) {
    var options = s.examOptions.copyWith(onNote: (note) {
      if (!notes.contains(note)) notes.add(note);
    }).withAudio(audio);
    return (m) async {
      try {
        return await s.askModel(m, system: '$system\n\n$solveSection', text: text, jpegs: images, options: options);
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

  /// Tek firma sırasında: cevap satırı olan ya da "soru yok" diyen cevap geçerlidir; değilse sıradaki model denenir.
  static bool _validReply(String text) => parseAnswerLines(answersPart(text)).isNotEmpty || isNoQuestion(text);

  bool _modelsReady() {
    if (s.activeModels(AiScope.sinav).isNotEmpty) return true;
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

  /// "Paragrafı çek": ortak paragraf kamerayla çekilir, hangi sorulara ait olduğu sorulur; sonraki sorularla birlikte gider.
  Future<void> startPassageCapture(Future<Uint8List?> Function() grab) async {
    if (busy) return;
    _cancel = false;
    error = '';
    notes.clear();
    await _scan(grab, single: true, passageShot: true);
  }

  /// "Kadraj kontrolü": kameranın o anki görüntüsüne kısa bir bakış; yazı okunuyor mu, soru kadrajda mı, sesle söylenir (çekim başlamaz).
  /// [grab] null: kamera yok; [sighter] null: yazı tanıma yok.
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
      try {
        sight = await sighter(jpeg);
      } catch (_) {}
      if (sight == null) return sayViewNoOcr;
      return viewVerdict(true, seen: true, issue: sight.issue, cut: sight.cut, question: sight.numbers.isNotEmpty || sight.looks);
    });
  }

  /// Tek soru çekiminden önce sesle konumlandırma: kadraj sorunu söylenir, kadraj uygun olunca (ya da süre dolunca) çekim başlar.
  /// Dönüş: false = durduruldu.
  Future<bool> _guide(Future<Uint8List?> Function() grab, Future<QuestionSight?> Function(Uint8List jpeg)? sighter) async {
    if (!s.settings.examGuidance || sighter == null) return true;
    _set(ExamPhase.scanning, 'Kadraj ayarlanıyor: soruyu görüntünün ortasına getirin.');
    final end = _nowSeconds + FramingTiming.guideSeconds;
    String? key;
    var looks = 0;
    String? saidKey;
    double? saidAt;
    while (!_cancel && !_disposed) {
      final now = _nowSeconds;
      if (now >= end) {
        await _say(sayGuideTimeout);
        return !_cancel;
      }
      final sight = await _look(grab, sighter);
      if (sight != null) {
        final trouble = sightTrouble(sight.issue, sight.cut, quietNoText: false);
        final fine = trouble == null && (sight.numbers.isNotEmpty || sight.looks);
        final nowKey = fine ? 'ok' : (trouble?.$1 ?? 'text_only');
        looks = nowKey == key ? looks + 1 : 1;
        key = nowKey;
        if (looks >= guideLooks) {
          if (fine) {
            await _say(sayGuideOk);
            return !_cancel;
          }
          if (key != saidKey || saidAt == null || now - saidAt >= FramingTiming.guideRepeat) {
            await _say(trouble?.$2 ?? sayViewTextOnly);
            saidKey = key;
            saidAt = _nowSeconds;
          }
        }
      }
      await Future<void>.delayed(Duration(milliseconds: (FramingTiming.guideTick * 1000).round()));
    }
    return false;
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
  Future<void> _scan(
    Future<Uint8List?> Function() grab, {
    Future<QuestionSight?> Function(Uint8List jpeg)? sighter,
    bool single = false,
    bool passageShot = false,
  }) async {
    await _beginExam();
    final seconds = single ? s.settings.examCaptureSeconds : s.settings.examScanSeconds, rate = s.settings.examScanRate;
    if (single && !passageShot && !await _guide(grab, sighter)) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    final collector = ScanCollector(seconds.toDouble(), rate: rate);
    scanLeft = seconds;
    if (passageShot) {
      _set(ExamPhase.scanning, 'Ortak paragraf çekiliyor: paragrafı görüntünün ortasında tutun.');
      await _say(passageCaptureStarted(seconds));
    } else if (single) {
      _set(ExamPhase.scanning, 'Soru çekiliyor: soruyu görüntünün ortasında tutun.');
      await _say(captureStarted(seconds));
    } else {
      _set(ExamPhase.scanning, 'Tarama sürüyor: kamerayı sayfaların üzerinde yavaşça gezdirin.');
      await _say('Tarama başladı. $seconds saniye.');
    }
    final cues = [for (final c in scanCues) if (c < seconds) c];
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
    while (!_cancel) {
      final t = now();
      final total = collector.seconds;
      final elapsed = collector.elapsed(t);
      final left = (total - elapsed).round().clamp(0, total.round()).toInt();
      if (left != scanLeft) {
        scanLeft = left;
        if (!_disposed) notifyListeners();
      }
      if (guided) {
        if (elapsed >= pageStart + SeriesTiming.reviewSeconds) {
          final (valid, damaged, blurry) = pageQuality(collector.shots, pageStart, pageStart + SeriesTiming.reviewSeconds);
          final bad = pageIsBad(valid, damaged, blurry);
          pageStart += SeriesTiming.reviewSeconds;
          if (bad && !retried) {
            retried = true;
            collector.seconds += SeriesTiming.reviewSeconds; // bu sayfa için bir kez daha süre
            unawaited(_say(reviewText(page, damaged, blurry)));
          } else {
            if (total - elapsed > 3) {
              // son sayfadan sonra "sonraki sayfaya geçin" denmez
              unawaited(_say(nextPageText(page, good: !bad, seen: solidRuns(confirmedNumbers(counts)))));
            }
            page++;
            retried = false;
            counts = <int, int>{};
          }
          final after = (elapsed ~/ SeriesTiming.slotSeconds + 1) * SeriesTiming.slotSeconds;
          if (after > nextSlot) nextSlot = after;
        } else if (elapsed >= nextSlot && total - elapsed > 2) {
          unawaited(_say(slotText(nextSlot)));
          nextSlot += SeriesTiming.slotSeconds;
        }
      } else if (cues.isNotEmpty && left <= cues.first) {
        cues.removeAt(0);
        unawaited(_say('$left saniye.'));
      }
      if (t - lastFrame > stallSeconds || t > collector.seconds + scanGrace + stallSeconds) break;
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
      if (guided && sighter != null && taken - looked >= 1.0) {
        // saniyede bir bakış: sayfada görülen soru numaraları
        looked = taken;
        try {
          final sight = await sighter(jpeg);
          for (final n in sight?.numbers ?? const <int>{}) {
            counts[n] = (counts[n] ?? 0) + 1;
          }
        } catch (_) {}
      }
      if (!collector.add(jpeg, m, taken)) break; // süre doldu
    }
    scanLeft = 0;
    if (_cancel) {
      _set(ExamPhase.idle, 'Tarama durduruldu.');
      return;
    }
    final shots = collector.finish();
    if (shots.isEmpty) {
      await _fail('Taramada hiç kare alınamadı. Kamera görüntüsünü denetleyin.');
      return;
    }
    if (passageShot) {
      // Ortak paragraf: en net kareler saklanır (yapay zekaya şimdi gitmez; sonraki sorularla birlikte gider)
      final stamp = _clock('');
      final paths = <String>[];
      final dir = await _folder();
      final best = bestJpegs(shots, passagePages);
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
    final images = [for (final x in sel.shots) x.jpeg];
    final pdf = jpegsToPdf(images, title: 'Tarama');
    final r = sel.report;
    scanReport = '${collector.seen} kare ölçüldü (${collector.damaged} bozuk); ${r.pages} kare seçildi (${r.damaged} bozuk, '
        '${r.blurry} bulanık, ${r.repeats} tekrar çıkarıldı; saniyede $sent kare ayarıyla ${r.perSecond} kare gönderilmiyor, '
        'kamera hızlı kaydığı için ${r.moved} kare fazladan gidiyor)'
        '${pdf == null ? '' : '; PDF ${(pdf.length / 1e6).toStringAsFixed(1)} MB'}';
    if (pdf != null) await _write('tarama_${_clock('')}.pdf', pdf);
    if (single) {
      await _say(verdict.bad ? forcedText : sayCaptureSending);
      // Kamerayla çekilen ortak paragrafın kareleri sorunun karelerinden önce gider
      final lead = session.hasPassage ? await _passageImages() : const <Uint8List>[];
      final passage = !session.hasPassage
          ? ''
          : lead.isNotEmpty
              ? passagePagesForCapture(lead.length, session.passageAll)
              : (session.passageText.isEmpty ? '' : passageForCapture(session.passageText, session.passageAll));
      final sentOk = await _sendScan(
        [...lead, ...images],
        'capture',
        captureText(session.expected, sel.labels.length, extra: s.settings.examExtraInstruction, passage: passage),
        'soru',
      );
      session.passageAnswered(_lastNumbers);
      await _saveAnswersState();
      if (!_disposed) notifyListeners();
      if (sentOk) await _drainPending();
      return;
    }
    await _say(verdict.bad ? forcedText : 'Tarama bitti. Gönderiliyor.');
    final text = pageText(session.expected, sel.labels.length, sel.labels, extra: s.settings.examExtraInstruction);
    if (await _sendScan(images, 'page', text, 'kamera')) await _drainPending();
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
      return s.solveSinav(
        _asker(docSystem, text, images),
        valid: _validReply,
        reread: false,
        cancelled: () => _cancel || stopAll,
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
    await _read(rows, announceNext: true);
  }

  /// Kareleri Sınav için işaretli modellere AYNI ANDA sorar: ilk gelen cevap kaydedilir ve okunur;
  /// üstünlük sırası daha yüksek model sonradan cevap verirse (ayara göre) cevap yenilenir ve yeniden okunur.
  /// Dönüş: gönderim başarısızsa hata cümlesi, değilse null. [quietFail]: hata söylenmez, çağıran ele alır (tarama saklanır).
  Future<String?> _ask(List<Uint8List> images, String system, String text, String origin,
      {Uint8List? audio, bool quietFail = false}) async {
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
    try {
      await s.solveSinav(
        _asker(system, text, images, audio: audio),
        valid: _validReply,
        cancelled: () => _cancel,
        onAnswer: (answer, {required bool first, required bool speak}) {
          if (_cancel) return;
          streamed = true;
          final items = parseAnswerLines(answersPart(answer.text));
          if (items.isEmpty) return;
          found = true;
          final rows = session.record(items, origin: origin, model: answer.model.label, time: _clock());
          _lastNumbers = [for (final r in rows) r.number];
          _takeNotes();
          saving = saving.then((_) => _saveAnswers());
          if (speak) reading = reading.then((_) => _read(rows, announceNext: false));
          if (!_disposed) notifyListeners();
        },
      );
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
    await _say('Sıradaki soru ${session.expected}.');
    _set(ExamPhase.idle, _readyText);
    return null;
  }

  // ---------------------------------------------------------------- cevapsız kalan tarama: saklama ve yeniden gönderme
  /// Bu açılışta kendiliğinden yeniden denenmiş taramalar (ilk kare dosyasının yolu).
  final Set<String> _retried = {};

  /// Taramayı gönderir. Gönderilemezse (internet yok, model cevap vermedi) kareleri saklanır ve hata, saklandığı bilgisiyle söylenir.
  /// Dönüş: gönderim başarılı mı.
  Future<bool> _sendScan(List<Uint8List> images, String kind, String text, String origin) async {
    final failure = await _ask(images, kind == 'capture' ? captureSystem : pageSystem, text, origin, quietFail: true);
    if (failure == null) return !_cancel;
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
