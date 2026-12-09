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
import 'exam_session.dart';
import 'jpeg_pdf.dart';
import 'pdf_pages.dart';

enum ExamPhase { idle, scanning, preparing, sending, reading }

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

  bool get busy => phase != ExamPhase.idle;

  static Future<Directory?> _defaultRoot() async {
    try {
      return Directory('${(await getApplicationDocumentsDirectory()).path}/Sinav');
    } catch (_) {
      return null;
    }
  }

  void _set(ExamPhase p, String text) {
    phase = p;
    status = text;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel = true;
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
      final dir = Directory('${root.path}/${session.folder}');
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
    final tts = s.tts;
    if (tts == null) return;
    try {
      await tts.speak(text);
    } catch (_) {}
  }

  Future<void> _fail(String text) async {
    error = text;
    _set(ExamPhase.idle, 'Hazır.');
    await _say(text);
  }

  /// Süren işi (tarama, gönderme, okuma) durdurur.
  Future<void> stop() async {
    _cancel = true;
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
  Future<String> Function(AiModel) _asker(String system, String text, List<Uint8List> images) {
    var options = s.examOptions;
    return (m) async {
      try {
        return await s.askModel(m, system: '$system\n\n$solveSection', text: text, jpegs: images, options: options);
      } on EngineError catch (e) {
        if (e.timedOut && options.thinking == 'high') {
          final limit = options.timeout ?? usualLimit;
          options = AskOptions(
            thinking: 'auto',
            highResolution: options.highResolution,
            timeout: limit < usualLimit ? limit : usualLimit,
          );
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
  Future<void> startScan(Future<Uint8List?> Function() grab) async {
    if (busy) return;
    if (!_modelsReady()) return;
    _cancel = false;
    error = '';
    notes.clear();
    final seconds = s.settings.examScanSeconds, rate = s.settings.examScanRate;
    final collector = ScanCollector(seconds.toDouble(), rate: rate);
    scanLeft = seconds;
    _set(ExamPhase.scanning, 'Tarama sürüyor: kamerayı sayfaların üzerinde yavaşça gezdirin.');
    await _say('Tarama başladı. $seconds saniye.');
    final cues = [for (final c in scanCues) if (c < seconds) c];
    final watch = Stopwatch()..start();
    double now() => watch.elapsedMicroseconds / 1e6;
    var lastFrame = now();
    while (!_cancel) {
      final t = now();
      final left = (seconds - collector.elapsed(t)).round().clamp(0, seconds).toInt();
      if (left != scanLeft) {
        scanLeft = left;
        if (!_disposed) notifyListeners();
      }
      if (cues.isNotEmpty && left <= cues.first) {
        cues.removeAt(0);
        unawaited(_say('$left saniye.'));
      }
      if (t - lastFrame > stallSeconds || t > seconds + scanGrace + stallSeconds) break;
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
    _set(ExamPhase.preparing, 'Kareler seçiliyor ve PDF hazırlanıyor…');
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
    await _say(verdict.bad ? forcedText : 'Tarama bitti. Gönderiliyor.');
    final text = pageText(session.expected, sel.labels.length, sel.labels, extra: s.settings.examExtraInstruction);
    await _ask(images, pageSystem, text, 'kamera');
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
    _set(ExamPhase.preparing, 'PDF okunuyor: $name');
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
  Future<void> _ask(List<Uint8List> images, String system, String text, String origin) async {
    final models = s.activeModels(AiScope.sinav);
    final megabytes = (images.fold<int>(0, (a, b) => a + b.length) / 1e6).toStringAsFixed(1);
    _set(
      ExamPhase.sending,
      s.examRace && models.length > 1
          ? '${models.length} modele aynı anda gönderildi ($megabytes MB), cevaplar bekleniyor…'
          : 'Yapay zekaya gönderildi ($megabytes MB), cevap bekleniyor…',
    );
    var streamed = false;
    var found = false;
    var reading = Future<void>.value();
    var saving = Future<void>.value();
    try {
      await s.solveSinav(
        _asker(system, text, images),
        valid: _validReply,
        cancelled: () => _cancel,
        onAnswer: (answer, {required bool first, required bool speak}) {
          if (_cancel) return;
          streamed = true;
          final items = parseAnswerLines(answersPart(answer.text));
          if (items.isEmpty) return;
          found = true;
          final rows = session.record(items, origin: origin, model: answer.model.label, time: _clock());
          saving = saving.then((_) => _saveAnswers());
          if (speak) reading = reading.then((_) => _read(rows, announceNext: false));
          if (!_disposed) notifyListeners();
        },
      );
    } catch (e) {
      await reading;
      if (_cancel) {
        _set(ExamPhase.idle, 'Durduruldu.');
        return;
      }
      if (!streamed) {
        await _fail(e is EngineError ? e.message : 'Yapay zeka cevap vermedi: $e');
        return;
      }
    }
    await reading;
    await saving;
    if (_cancel) {
      _set(ExamPhase.idle, 'Durduruldu.');
      return;
    }
    if (!found) {
      _set(ExamPhase.idle, 'Gönderilen görüntülerde soru bulunamadı.');
      await _say('Soru bulunamadı.');
      return;
    }
    await _say('Sıradaki soru ${session.expected}.');
    _set(ExamPhase.idle, _ready);
  }
}
