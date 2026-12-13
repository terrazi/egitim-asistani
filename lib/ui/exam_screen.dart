import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../camera/camera_source.dart';
import '../camera/lookcam_battery.dart';
import '../camera/lookcam_camera_source.dart';
import '../core/edition.dart';
import '../core/system_channel.dart';
import '../rag/cloud_engines.dart';
import '../audio/stt_service.dart';
import '../sinav/exam_commands.dart';
import '../sinav/exam_flow.dart';
import '../sinav/exam_say.dart';
import '../sinav/exam_system.dart';
import '../sinav/exam_watch.dart';
import '../sinav/jpeg_pdf.dart';
import '../sinav/question_spotter.dart';
import '../sinav/shortcuts.dart';
import 'app_guard.dart';
import 'egitim_home.dart' show GuardGroup, ModelPackNotice;
import 'main_shell.dart';
import 'shell_nav.dart';
import 'widgets.dart';

/// Sınav ekranı (Windows programındaki Sınav bölümüyle aynı düzen ve aynı komutlar):
/// kamera görüntüsü, "Taramayı başlat / Durdur / Cevapları yeniden oku / Sustur / Yeni test",
/// durum ve cevap tablosu. Tarama süresince kareler toplanır; süre dolunca en net kareler
/// seçilir, Sınav için işaretli modellere gönderilir, cevaplar kaydedilir ve sesli okunur.
class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, required this.services, this.flow, this.openCamera = true});
  final AppServices services;

  /// Sınamalar hazır bir akış verebilir.
  final ExamFlow? flow;

  /// Sınamalarda kamera açılmaz.
  final bool openCamera;

  /// Zamanlayıcı her tetiklendiğinde artar: açık olan Sınav ekranı kamerayı bekleyip taramayı başlatır.
  static final ValueNotifier<int> autoScan = ValueNotifier<int>(0);

  /// Zamanlayıcının son tetiklenme anı (ekran sonradan açılırsa isteği kaçırmasın).
  static DateTime? autoScanAt;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

const Map<String, String> _replyLabels = {'yes': 'Evet', 'no': 'Hayır', 'continue': 'Devam', 'again': 'Tekrar', 'finish': 'Bitir'};

class _ExamScreenState extends State<ExamScreen> {
  late final ExamFlow _flow = widget.flow ?? ExamFlow(widget.services);
  CameraSource? _source;
  final LowBatteryWatcher _lowBattery = LowBatteryWatcher();
  bool _opening = false;
  bool _disposed = false;
  bool _voiceRunning = false;
  String _heard = '';
  ({String path, String name})? _lastPdf;
  String? _cameraError;

  AppServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    // İngilizce dikte (eski englishDictation): okunan sorunun sesi telefondaki tanıyıcıdan İngilizce olarak da geçer
    _flow.englishOf ??= (wav) async => (await s.stt?.transcribeAs(wav, 'en')) ?? '';
    // Yerel model resim göremez: kameradan gelen sorunun yazısı telefondaki yazı tanımayla okunup ona verilir
    _flow.ocrReader ??= (jpeg) async {
      final info = jpegInfo(jpeg);
      if (info == null) return null;
      return s.ocr.readSight(jpeg, info.$1, info.$2);
    };
    // Kestirmeler (iPhone; eski Sesli Kontrol): elle çalıştırma ve çekimden sonra internete dönüş
    if (Platform.isIOS) {
      _flow.runShortcutStep ??= (step) async {
        final (kind, _) = await _shortcuts.run(s.settings.shortcutName(step));
        return shortcutRan(step, kind);
      };
      _flow.afterCamera ??= _internetAfterCamera;
    }
    _watchTimer = Timer.periodic(const Duration(seconds: 1), (_) => _watchTick());
    s.localBusy.addListener(_onLocalBusy);
    MainShell.active.addListener(_onTab);
    ExamScreen.autoScan.addListener(_onAutoScan);
    _seenAutoScan = ExamScreen.autoScan.value;
    _onTab();
    // Zamanlayıcı bu ekranı az önce açtıysa (son 5 sn) tarama isteği bu ekrana aittir.
    if (ExamScreen.autoScanAt != null && DateTime.now().difference(ExamScreen.autoScanAt!).inSeconds < 5) {
      unawaited(_timedScan());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    s.localBusy.removeListener(_onLocalBusy);
    MainShell.active.removeListener(_onTab);
    ExamScreen.autoScan.removeListener(_onAutoScan);
    _autoTimer?.cancel();
    _watchTimer?.cancel();
    s.stt?.stopListening();
    unawaited(_closeCamera());
    if (widget.flow == null) _flow.dispose();
    super.dispose();
  }

  /// Kamera yalnız bu sekme görünürken açık tutulur (Soru Çöz'ün kamerasıyla çakışmasın).
  void _onTab() {
    if (!widget.openCamera) return;
    if (MainShell.active.value == 'sinav') {
      unawaited(_openCamera());
      unawaited(_voiceLoop());
    } else {
      if (_voiceRunning) s.stt?.stopListening(); // başka sekmenin mikrofonuyla çakışmasın
      if (!_flow.busy) unawaited(_closeCamera());
    }
  }

  /// Kamera, yerel model çalıştığı için kapatıldı (bitince yeniden açılır).
  bool _closedForLocal = false;

  /// Yerel model Sınav sorusu üzerinde çalışırken kamera kapatılır: tarama bitmiş, kareler alınmıştır; model düşünürken kamera
  /// görüntüsü bellek ve işlemci harcamasın (küçük bellekli telefonda kapanmaya karşı). Otomatik taramada kamera, küçük bellekli
  /// telefonda (iPhone 12 mini) yine kapatılır; ötekilerde açık kalır. Otomatik tarama kareyi o anki kameradan alır ([_liveGrab]).
  void _onLocalBusy() {
    if (_disposed) return;
    if (s.localBusy.value) {
      if (_source != null && (!_flow.auto || s.profile.lowMemory)) {
        _closedForLocal = true;
        unawaited(_closeCamera());
      }
      return;
    }
    if (!_closedForLocal) return;
    _closedForLocal = false;
    if (widget.openCamera && (MainShell.active.value == 'sinav' || _flow.auto)) unawaited(_openCamera());
  }

  int _seenAutoScan = 0;

  void _onAutoScan() {
    if (ExamScreen.autoScan.value == _seenAutoScan) return;
    _seenAutoScan = ExamScreen.autoScan.value;
    unawaited(_timedScan());
  }

  Timer? _autoTimer;

  // ---- kestirmeler (iPhone; eski ShortcutRunner, repairLoop, returnToInternet, RecoveryReason.network)
  final ShortcutRunner _shortcuts = ShortcutRunner(SystemChannel.runShortcut);
  bool _netRepairing = false;

  /// Sınav sürüyor ya da iş var: onarım sesle söylenir (sınav başlamamışken sessiz; eski oturum başı da sessizdi).
  bool get _speakRepairs => _flow.busy || (_flow.session.started && !_flow.session.finished);

  Future<bool> _online() async {
    try {
      final (network, reachable, _) = await (_flow.system ??= PhoneSystem(s, live: () => _source != null)).internet();
      return network && reachable;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _waitOnline(int seconds) async {
    for (var waited = 0; waited <= seconds && !_disposed; waited += 2) {
      if (await _online()) return true;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  /// Çekimden sonra internete dönüş (eski returnToInternet): "Bağlantılar hep açık"ta internet varsa hiçbir şey yapılmaz, yoksa
  /// hücresel kestirmesi; eski düzende kamera kapatılır ve internete dönüş kestirmesi çalışır.
  Future<void> _internetAfterCamera() async {
    if (s.settings.camera.kind != CameraKind.lookcam) return;
    final stay = s.settings.examStayOnWifi;
    final online = stay ? await _waitOnline(stayInternetCheck) : false;
    final name = internetAfterCapture(stay, online, s.settings.shortcutName('internet'), s.settings.shortcutName('cellular'));
    if (name.isEmpty) return;
    if (!stay) await _closeCamera();
    _flow.notice(sayGapInternetSwitch);
    for (var attempt = 0; attempt < internetTries && !_disposed; attempt++) {
      final (kind, _) = await _shortcuts.run(name);
      if ((kind == 'ok' || kind == 'zaman') && await _waitOnline(internetWait)) return;
      if (kind == 'yok' || kind == 'desteklenmiyor') return;
    }
  }

  HeadsetWatch _headsetWatch = HeadsetWatch();
  bool _routeProbing = false;
  double _lastRouteCheck = -100;

  Future<void> _checkHeadset() async {
    try {
      final status = await SystemChannel.deviceStatus();
      final outputs = (status['outputs'] as List?) ?? const [];
      final has = outputs.any((o) => o is Map && const {'wired', 'bluetooth', 'usb'}.contains(o['type']));
      final r = _headsetWatch.update(has, _watchClock.elapsedMilliseconds / 1000.0);
      if (r == null || _disposed) return;
      if (r.$1 == 'back') {
        _flow.notice(r.$2);
        return;
      }
      final name = s.settings.shortcutName(r.$2);
      if (name.isEmpty) return;
      if (r.$2 == 'output') _flow.notice(sayHardwareRepairing);
      await _shortcuts.run(name);
    } catch (_) {
    } finally {
      _routeProbing = false;
    }
  }

  bool _wifiRepairing = false;
  Future<void> _repairCameraWifi() async {
    final name = s.settings.shortcutName('wifi');
    if (name.isEmpty || _wifiRepairing || _flow.busy) return;
    _wifiRepairing = true;
    try {
      _flow.notice(sayCameraRepairing);
      await _shortcuts.run(name);
    } finally {
      _wifiRepairing = false;
    }
  }

  /// İnternet koptu (nöbetçi söyledi): hücresel kestirmesi, internet gelmezse bağlantı sıfırlama (eski RecoveryReason.network).
  Future<void> _repairNetwork() async {
    if (_netRepairing || !Platform.isIOS) return;
    _netRepairing = true;
    try {
      for (final step in recoverySteps('network')) {
        final name = s.settings.shortcutName(step);
        if (name.isEmpty || _disposed) continue;
        if (step == 'reset') _flow.notice(sayNetworkResetting);
        await _shortcuts.run(name);
        if (await _waitOnline(step == 'reset' ? internetWait : networkResetWait)) return;
      }
    } finally {
      _netRepairing = false;
    }
  }

  // ---- nöbetçi (eski "Anında tespit" ve "Kamera kapalıysa kontrol aralığı")
  Timer? _watchTimer;
  NetWatch _netWatch = NetWatch();
  CameraWatch _cameraWatch = CameraWatch();
  bool _netProbing = false;
  final Stopwatch _watchClock = Stopwatch()..start();

  /// Sınav sürerken: internet kopunca ve dönünce, Wi-Fi kameraya ulaşılamayınca, aralıkla ve dönünce söylenir. Sınav başlamamışsa susar.
  /// "Ses yalnız kulaklıktan" açıkken kulaklık bağlı değil: ekranda yazılır (program susar, okunanlar ekranda kalır).
  bool _noHeadphones = false;
  double _lastPhonesCheck = -1e9;
  bool _phonesProbing = false;

  Future<void> _checkPhonesOnly() async {
    try {
      var missing = false;
      if (s.headphonesOnlyNow) {
        final outputs = ((await SystemChannel.deviceStatus())['outputs'] as List?) ?? const [];
        missing = !outputs.any((o) => o is Map && const {'wired', 'bluetooth', 'usb'}.contains(o['type']));
      }
      if (!_disposed && mounted && missing != _noHeadphones) setState(() => _noHeadphones = missing);
    } catch (_) {
    } finally {
      _phonesProbing = false;
    }
  }

  void _watchTick() {
    if (_disposed) return;
    final now = _watchClock.elapsedMilliseconds / 1000.0;
    if (!_phonesProbing && now - _lastPhonesCheck >= 3) {
      _lastPhonesCheck = now;
      _phonesProbing = true;
      unawaited(_checkPhonesOnly());
    }
    final session = _flow.session;
    if (!session.started || session.finished) {
      _netWatch = NetWatch();
      _cameraWatch = CameraWatch();
      _headsetWatch = HeadsetWatch();
      return;
    }
    // Kulaklık yolu (iPhone; eski ses yolu nabzı): kulaklık yoldan çıkınca çıkış kestirmesi, sonra Bluetooth, sonra sıfırlama
    if (Platform.isIOS && !_routeProbing && now - _lastRouteCheck >= 2) {
      _lastRouteCheck = now;
      _routeProbing = true;
      unawaited(_checkHeadset());
    }
    if (s.settings.examInstantDetection && _netWatch.due(now) && !_netProbing) {
      _netProbing = true;
      unawaited(() async {
        try {
          final (network, reachable, _) = await (_flow.system ??= PhoneSystem(s, live: () => _source != null)).internet();
          final text = _netWatch.update(network && reachable, _watchClock.elapsedMilliseconds / 1000.0);
          if (text != null && !_disposed) _flow.notice(text);
          if (text == sayNetworkLost && !_disposed) unawaited(_repairNetwork());
        } catch (_) {
        } finally {
          _netProbing = false;
        }
      }());
    }
    final source = _source;
    if (s.settings.camera.kind == CameraKind.lookcam && source is LookcamCameraSource) {
      final text = _cameraWatch.update(source.live, now, s.settings.examCameraCheckMinutes);
      if (text != null) _flow.notice(text);
      // Kamera düştü (ve aralıkla hâlâ düşük): iPhone'da Wi-Fi onarım kestirmesi (eski CameraWatch → "Kamera Bağlantısını Onar")
      if (text != null && !source.live && Platform.isIOS) unawaited(_repairCameraWifi());
    }
  }

  /// Zamanlayıcı: kamera görüntüsü gelene kadar (en çok 90 sn) bekler, sonra taramayı başlatır.
  Future<void> _timedScan() async {
    if (!widget.openCamera) return;
    ExamScreen.autoScanAt = null;
    _autoTimer?.cancel();
    var ticks = 0;
    var checking = false;
    _autoTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (checking) return; // kamera açılıyor ya da onarılıyor: süre sayılmaz
      if (!mounted || _disposed || _flow.busy || ++ticks > 90) {
        timer.cancel();
        return;
      }
      checking = true;
      try {
        if (_source == null) await _openCamera(repair: true);
        final source = _source;
        if (source == null) return;
        final frame = await source.captureJpeg();
        if (frame != null && mounted && !_disposed && !_flow.busy) {
          timer.cancel();
          unawaited(_flow.startScan(source.captureJpeg));
        }
      } catch (_) {
        // kamera henüz hazır değil: bir sonraki saniyede yeniden denenir
      } finally {
        checking = false;
      }
    });
  }

  bool get _voiceWanted =>
      mounted && !_disposed && !_dictating && widget.openCamera && MainShell.active.value == 'sinav' && s.settings.examVoiceCommands;

  /// Soru sesle okunurken komut dinleyicisi susar (mikrofon tek elde olsun).
  bool _dictating = false;

  /// Sesle okunan soruyu dinler: parça parça yazıya döker; söz "Cevapla" / "Gönder" / "Tamam" ile bitince ya da ayardaki süre kadar
  /// sessizlik olunca biter. Dönüş: (dikte metni, WAV ya da null, neden).
  Future<(String, Uint8List?, String)> _listenQuestion(bool Function() cancelled) async {
    final stt = s.stt;
    if (stt == null || !await stt.hasPermission()) return ('', null, 'nospeech');
    _dictating = true;
    try {
      stt.stopListening(); // komut dinleyicisi mikrofonu bıraksın
      for (var i = 0; i < 100 && _voiceRunning; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final parts = <String>[];
      // her dinlemenin sesi ve ait olduğu söz sırası ("son cümleyi sil" son sözü sesiyle birlikte siler; metni çıkmayan ses de saklanır)
      final chunks = <(int, Uint8List)>[];
      final silence = Duration(seconds: s.settings.examDictationSilence);
      var quietSince = DateTime.now();
      var reason = 'nospeech';
      while (true) {
        if (cancelled()) {
          reason = 'stopped';
          break;
        }
        final mic = await s.resolveMic();
        var heardPcm = Uint8List(0);
        final result = await stt.listenOnce(
          device: mic?.device,
          onWav: (wav) {
            if (wav.length > 44) heardPcm = wav.sublist(44);
          },
        );
        if (cancelled()) {
          reason = 'stopped';
          break;
        }
        if (result.outcome == SttOutcome.error) {
          if (parts.isEmpty) throw EngineError(result.text);
          reason = 'interrupted'; // okuma yarıda kesildi (mikrofon / arama): akış kalan kısmı ister (akıllı devam)
          break;
        }
        if (result.outcome == SttOutcome.text) {
          parts.add(result.text.trim());
          chunks.add((parts.length - 1, heardPcm));
          quietSince = DateTime.now();
          if (endsWithDelete(result.text)) {
            // "son cümleyi sil": son söz (komut ayrı söylendiyse ondan önceki söz) silinir, söylenir; okumaya devam edilir
            final (keep, notice) = deleteLastSentence(parts);
            parts.removeRange(keep, parts.length);
            chunks.removeWhere((c) => c.$1 >= keep);
            if (mounted) setState(() => _heard = parts.join(' '));
            try {
              await s.tts?.speak(notice);
            } catch (_) {}
            continue;
          }
          if (mounted) setState(() => _heard = parts.join(' '));
          if (endsWithCancel(result.text)) {
            reason = 'cancelled'; // "soruyu iptal et", "soruyu atla", "paragrafı iptal et" (akış hangisi olduğuna bakar)
            break;
          }
          if (endsWithEndWord(result.text)) {
            reason = 'word';
            break;
          }
        } else {
          if (heardPcm.isNotEmpty) chunks.add((parts.length, heardPcm));
          if (DateTime.now().difference(quietSince) < silence) continue;
          reason = parts.isEmpty ? 'nospeech' : 'done';
          break;
        }
      }
      final pcm = BytesBuilder();
      for (final c in chunks) {
        pcm.add(c.$2);
      }
      return (parts.join(' '), pcm.isEmpty ? null : wavFromPcm(pcm.takeBytes()), reason);
    } finally {
      _dictating = false;
      unawaited(_voiceLoop());
    }
  }

  /// Sınav sekmesi görünürken mikrofonu dinler; duyulan söz bir komutsa uygular (Windows'taki sesli
  /// komutların aynısı). Konuşma tanıma (model paketi) yoksa sessizce çalışmaz; düğmeler her zaman çalışır.
  Future<void> _voiceLoop() async {
    if (_voiceRunning) return;
    final stt = s.stt;
    if (stt == null || !_voiceWanted) return;
    _voiceRunning = true;
    try {
      if (!await stt.hasPermission()) return;
      var errors = 0;
      while (_voiceWanted) {
        final mic = await s.resolveMic();
        final result = await stt.listenOnce(device: mic?.device);
        if (!_voiceWanted) break;
        if (result.outcome == SttOutcome.error) {
          if (++errors >= 3) break; // mikrofon kullanılamıyor: ısrar etme
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        errors = 0;
        if (result.outcome != SttOutcome.text) continue;
        final command = examCommandOf(result.text);
        if (mounted) setState(() => _heard = command == null ? '' : result.text.trim());
        if (command != null) {
          await runCommand(command, fromVoice: true, number: examAnswerNumber(result.text), name: examNamedCommand(result.text));
        }
      }
    } catch (_) {
      // dinleme açılamadı: düğmeler çalışmaya devam eder
    } finally {
      _voiceRunning = false;
    }
  }

  /// Düğme ya da sesli komut. Sesle gelen komut yapılamıyorsa nedeni sesli de söylenir.
  Future<void> runCommand(ExamCommand command, {bool fromVoice = false, int? number, String? name}) async {
    const busyText = 'Önce süren işlem bitmeli ya da durdurulmalı.';
    String? why;
    switch (command) {
      case ExamCommand.scan:
        if (_flow.auto) {
          _flow.autoGo(); // otomatik tarama beklerken "Başla": beklemeden başlatır
        } else if (_flow.busy) {
          why = 'Önce süren işlem bitmeli ya da durdurulmalı.';
        } else {
          unawaited(_scan());
        }
      case ExamCommand.auto:
        if (_flow.busy) {
          why = 'Önce süren işlem bitmeli ya da durdurulmalı.';
        } else {
          unawaited(_auto());
        }
      case ExamCommand.stop:
        await _flow.stop();
      case ExamCommand.pdf:
        final last = _lastPdf;
        if (_flow.busy) {
          why = 'Önce süren işlem bitmeli ya da durdurulmalı.';
        } else if (last == null) {
          why = 'Önce ekrandan bir PDF dosyası seçin.';
        } else {
          unawaited(_flow.sendPdf(last.path, name: last.name));
        }
      case ExamCommand.repeat:
        if (_flow.busy) {
          why = 'Önce süren işlem bitmeli ya da durdurulmalı.';
        } else if (_flow.session.rows.isEmpty) {
          why = 'Okunacak cevap yok.';
        } else {
          unawaited(_flow.repeat());
        }
      case ExamCommand.clear:
        if (!await _flow.clear()) why = 'Önce süren işlem bitmeli ya da durdurulmalı.';
      case ExamCommand.status:
        // süren iş varken (tarama, gönderme) o anki durum; boştayken cevap sayısı, sıradaki numara ve bölüm
        unawaited(_flow.busy ? _speak(_flow.status) : _flow.sayStatus());
      case ExamCommand.review:
        if (_flow.busy) {
          why = busyText;
        } else if (_flow.session.rows.isEmpty) {
          unawaited(_flow.sayLast()); // "Tekrarlanacak cevap yok."
        } else {
          unawaited(_flow.review());
        }
      case ExamCommand.last:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_flow.sayLast());
        }
      case ExamCommand.capture:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_capture());
        }
      case ExamCommand.dictate:
        if (_flow.busy) {
          why = busyText;
        } else {
          _flow.listener ??= s.stt == null ? null : _listenQuestion;
          unawaited(_flow.startDictation());
        }
      case ExamCommand.heard:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_flow.sayHeard());
        }
      case ExamCommand.deleteLast:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_flow.deleteLast());
        }
      case ExamCommand.renumber:
        if (_flow.busy) {
          why = busyText;
        } else {
          _flow.listener ??= s.stt == null ? null : _listenQuestion;
          unawaited(_flow.renumber());
        }
      case ExamCommand.deleteNumber:
        if (_flow.busy) {
          why = busyText;
        } else {
          _flow.listener ??= s.stt == null ? null : _listenQuestion;
          unawaited(_flow.deleteNumber());
        }
      case ExamCommand.missing:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_flow.sayMissing());
        }
      case ExamCommand.answer:
        final n = number;
        if (_flow.busy) {
          why = busyText;
        } else if (n != null) {
          unawaited(_flow.sayAnswer(n));
        }
      case ExamCommand.end:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_flow.endTest());
        }
      case ExamCommand.endSection:
        if (_flow.busy) {
          why = busyText;
        } else if (_flow.session.section <= 0) {
          why = sayNoSections;
        } else {
          unawaited(_flow.endSection());
        }
      case ExamCommand.help:
        if (_flow.busy) {
          why = busyText;
        } else {
          unawaited(_flow.sayHelp());
        }
      case ExamCommand.sayAgain:
        if (!_flow.busy) unawaited(_flow.sayAgain());
      case ExamCommand.named:
        // raporlar ve ses / kamera ayarı: iş sürerken de söylenebilir (araya kısa bilgi olarak okunur)
        _flow.system ??= PhoneSystem(s, live: () => _source != null);
        switch (name ?? '') {
          case '':
            break;
          case 'resend':
            if (_flow.busy) {
              why = busyText;
            } else {
              unawaited(_flow.resend());
            }
          case 'view_check':
            unawaited(_viewCheck());
          case 'trial':
            unawaited(_trial());
          case 'cancel_passage':
            if (_flow.busy) {
              why = busyText;
            } else {
              unawaited(_flow.cancelPassage());
            }
          case 'capture_passage':
            if (_flow.busy) {
              why = busyText;
            } else {
              unawaited(_capturePassage());
            }
          default:
            unawaited(_flow.named(name ?? ''));
        }
      case ExamCommand.yes:
      case ExamCommand.no:
      case ExamCommand.goOn:
      case ExamCommand.again:
      case ExamCommand.finish:
        // soru sorulmamışken duyulan "evet", "devam"… komut değildir
        final taken = _flow.reply(examReplyNames[command]!);
        if (!taken && !fromVoice) why = 'Şu anda bu cevabı bekleyen bir soru yok.';
    }
    if (why != null) {
      _snack(why, spoken: fromVoice);
    }
  }

  Future<void> _speak(String text) async {
    if (!s.settings.examReadAnswers) return;
    try {
      await s.tts?.speak(text);
    } catch (_) {}
  }

  /// Kamerayı açar. iPhone'da Wi-Fi kamerasına bağlanılamazsa kestirmelerle onarılır (eski repairLoop): Wi-Fi onarım kestirmesi,
  /// iki onarımdan sonra bir kez bağlantı sıfırlama; ilk deneme dahil en çok beş deneme. "Bağlantılar hep açık" kapalıysa ilk
  /// denemeden önce "Kameraya Geç" çalışır.
  /// [repair]: kullanıcı kamerayla bir iş istedi (tarama, çekim, kadraj…): bağlanılamazsa kestirmelerle onarılır. Sekme açılınca
  /// yapılan bağlanma onarım yapmaz (kamera kapalıyken boşuna kestirme ve uçak modu çalışmasın).
  Future<void> _openCamera({bool repair = false}) async {
    if (_source != null || _opening) return;
    _opening = true;
    // Boşta duran büyük dil modeli kamerayla birlikte bellekte kalmasın (Android programı kapatabiliyor); gerekince yeniden yüklenir
    await s.freeForCamera();
    final st = s.settings;
    final repairs = repair && Platform.isIOS && st.camera.kind == CameraKind.lookcam;
    final stay = st.examStayOnWifi;
    var repairMissing = false, resetDone = false;
    for (var attempt = 0; attempt <= (repairs ? cameraRepairs : 0) && !_disposed; attempt++) {
      if (repairs) {
        final camera = st.shortcutName('camera');
        final (name, doReset) =
            cameraAttempt(attempt, stay, camera, st.shortcutName('wifi'), st.shortcutName('reset'), repairMissing: repairMissing, resetDone: resetDone);
        if (attempt > 0 && name.isEmpty && !doReset) break; // onarım kestirmesi yazılmamış: yeniden denemenin anlamı yok
        if (doReset) {
          resetDone = true;
          if (_speakRepairs) _flow.notice(sayCameraResetting);
          await _shortcuts.run(st.shortcutName('reset'));
          if (_speakRepairs) _flow.notice(sayCameraResetDone);
        } else if (attempt > 0 && _speakRepairs) {
          _flow.notice(sayCameraRepairing);
        }
        if (name.isNotEmpty) {
          final (kind, message) = await _shortcuts.run(name);
          if (kind == 'hata' && shortcutMissing(message) && attempt > 0 && name != camera) repairMissing = true;
          if (kind == 'desteklenmiyor') break;
        }
      }
      if (await _tryOpen()) break;
    }
    _opening = false;
    if (mounted) setState(() {});
  }

  /// Kamerayı bir kez açmayı dener.
  Future<bool> _tryOpen() async {
    final source = createCameraSource(s.settings.camera, detailed: true);
    try {
      await source.open();
      _source = source;
      debugPrint('[kamera] acildi: ${s.settings.camera.kind.name}');
      _cameraError = null;
      if (source is LookcamCameraSource) {
        source.onBattery = _cameraBattery;
        _flow.cameraBattery = () => source.batteryLevel;
      } else {
        _flow.cameraBattery = null;
      }
      return true;
    } catch (e) {
      _cameraError = friendlyError(e);
      try {
        await source.close();
      } catch (_) {}
      return false;
    }
  }

  Future<void> _closeCamera() async {
    final source = _source;
    _source = null;
    if (source == null) return;
    debugPrint('[kamera] kapatiliyor');
    try {
      await source.close();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  /// "PDF'i gönder": soru PDF'i seçilir, sayfaları yapay zekaya gönderilir (Windows'taki düğmenin aynısı).
  Future<void> _sendPdf() async {
    ({String path, String name, String ext})? picked;
    try {
      picked = await SystemChannel.pickDocument();
    } catch (e) {
      _snack('Dosya seçilemedi: $e');
      return;
    }
    if (picked == null) return;
    if (picked.ext != 'pdf') {
      _snack('Seçilen dosya PDF değil: ${picked.name}');
      return;
    }
    _lastPdf = (path: picked.path, name: picked.name);
    await _flow.sendPdf(picked.path, name: picked.name);
  }

  Future<void> _scan() async {
    await _openCamera(repair: true);
    final source = _source;
    if (source == null) {
      _snack(_cameraError ?? 'Kamera görüntüsü yok. Ayarlar > Sınav > Kamera seçimini denetleyin.');
      return;
    }
    await _flow.startScan(
      source.captureJpeg,
      sighter: s.settings.examSeriesGuidance ? await _sighter(source) : null,
    );
  }

  /// "Soruyu çek": kameranın önündeki tek soru.
  Future<void> _capture() async {
    await _openCamera(repair: true);
    final source = _source;
    if (source == null) {
      _snack(_cameraError ?? 'Kamera görüntüsü yok. Ayarlar > Sınav > Kamera seçimini denetleyin.');
      return;
    }
    await _flow.startCapture(source.captureJpeg, sighter: s.settings.examGuidance ? await _sighter(source) : null);
  }

  /// "Paragrafı çek": ortak paragraf kamerayla çekilir.
  Future<void> _capturePassage() async {
    await _openCamera(repair: true);
    final source = _source;
    if (source == null) {
      _snack(_cameraError ?? 'Kamera görüntüsü yok. Ayarlar > Sınav > Kamera seçimini denetleyin.');
      return;
    }
    _flow.listener ??= s.stt == null ? null : _listenQuestion;
    await _flow.startPassageCapture(source.captureJpeg);
  }

  /// "Deneme çekimi": bir tarama süresi çekilir; video, PDF ve rapor Deneme klasörüne yazılır (yapay zekaya gitmez).
  Future<void> _trial() async {
    if (!_flow.busy) await _openCamera(repair: true);
    final source = _source;
    final started = await _flow.startTrial(source?.captureJpeg, sighter: source == null ? null : await _sighter(source));
    if (!started && _flow.busy) _snack('Önce süren işlem bitmeli ya da durdurulmalı.');
  }

  /// "Kadraj kontrolü": kameranın o anki görüntüsüne bakılır ve durum sesle söylenir.
  Future<void> _viewCheck() async {
    if (!_flow.busy) await _openCamera(repair: true);
    final source = _source;
    await _flow.viewCheck(grab: source?.captureJpeg, sighter: source == null ? null : await _sighter(source));
  }

  /// Wi-Fi kameranın pili değişti: düşükse (tarama sürerken) bir kez sesle uyarılır.
  void _cameraBattery(Object level) {
    final low = _lowBattery.update(level);
    if (low == null || !_flow.busy) return;
    final text = cameraBatteryLow(low);
    if (s.settings.examGuidanceVoice && s.settings.examStatusNotices) _flow.notice(text); // durum haberi (eski: say(status: true))
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  /// Otomatik tarama: karedeki soruyu görmek için telefondaki yazı tanıma kullanılır (yoksa tarama süreyle / "Başla" ile başlar).
  Future<void> _auto() async {
    await _openCamera(repair: true);
    final source = _source;
    if (source == null) {
      _snack(_cameraError ?? 'Kamera görüntüsü yok. Ayarlar > Sınav > Kamera seçimini denetleyin.');
      return;
    }
    await _flow.startAuto(_liveGrab, sighter: await _sighter(source));
  }

  /// O anda açık kameranın karesi: kamera kapatılıp yeniden açılsa da (yerel model çalışırken, onarımda) yeni kameradan alınır.
  Future<Uint8List?> _liveGrab() async {
    final source = _source;
    return source == null ? null : await source.captureJpeg();
  }

  /// Karedeki soruları bulan fonksiyon (telefondaki yazı tanıma); bu cihazda çalışmıyorsa null.
  Future<Future<QuestionSight?> Function(Uint8List jpeg)?> _sighter(CameraSource source) async {
    Future<QuestionSight?> sight(Uint8List jpeg) async {
      final info = jpegInfo(jpeg);
      if (info == null) return null;
      return s.ocr.readSight(jpeg, info.$1, info.$2);
    }

    try {
      final first = await source.captureJpeg();
      if (first != null) await sight(first);
      return sight;
    } catch (_) {
      return null;
    }
  }

  /// Ekranda kısa uyarı. "Uyarıları sesli söyle" açıksa (ve program o an başka bir şey okumuyorsa) sesli de söylenir.
  void _snack(String m, {bool spoken = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
    if ((spoken || s.settings.examSpokenWarnings) && !_flow.busy) unawaited(_speak(m));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: ShellNav.leadingOf(context),
        title: const Text('Sınav'),
        actions: [
          IconButton(tooltip: 'Ekranı kilitle', icon: const Icon(Icons.lock_outline), onPressed: AppGuard.lock),
          ...ShellNav.actionsOf(context),
        ],
      ),
      body: ListenableBuilder(
        listenable: _flow,
        builder: (context, _) {
          final rows = _flow.session.rows;
          final scanning = _flow.phase == ExamPhase.scanning;
          if (s.settings.examLastShotOff && _flow.lastShot != null) {
            // "Son fotoğrafı ana ekranda gösterme" açılınca eski küçük resim de silinir (eski: onChange lastShotOff)
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _flow.clearLastShot();
            });
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (kSingleModule) ModelPackNotice(services: s),
              if (_noHeadphones)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    key: const Key('noHeadphones'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      'Kulaklık bağlı değil. “Ses yalnız kulaklıktan” açık olduğu için program telefonun hoparlöründen '
                      'konuşmaz; söylenecekler yalnız ekranda. Kulaklığı bağlayınca ses kendiliğinden döner.',
                      style: TextStyle(color: theme.colorScheme.onErrorContainer),
                    ),
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_flow.status, style: theme.textTheme.titleLarge),
                      if (scanning)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('Kalan süre: ${_flow.scanLeft} sn', style: theme.textTheme.headlineSmall),
                        ),
                      if (_flow.scanReport.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(_flow.scanReport, style: theme.textTheme.bodySmall),
                        ),
                      // "Son fotoğraf": kameranın en son çektiği sayfa (eski: lastShotCard); ayar açıksa gösterilmez
                      if (!s.settings.examLastShotOff && _flow.lastShot != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Son fotoğraf', style: theme.textTheme.bodySmall),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 220),
                                  child: Image.memory(_flow.lastShot!, key: ValueKey(_flow.lastShotId), fit: BoxFit.contain, gaplessPlayback: true,
                                      semanticLabel: 'Kameranın en son çektiği sayfa'),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(_flow.lastShotInfo, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      for (final note in _flow.notes)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(note, style: theme.textTheme.bodySmall),
                        ),
                      if (_flow.error.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(_flow.error, style: TextStyle(color: theme.colorScheme.error)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (widget.openCamera && s.settings.examPreviewOff)
                Container(
                  key: const Key('examPreviewOff'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(16)),
                  child: Text(
                    _source != null
                        ? 'Canlı ön izleme kapalı (pil tasarrufu). Tarama ve çekim aynen çalışır.'
                        : (_cameraError ?? (_opening ? 'Kamera açılıyor…' : 'Kamera kapalı.')),
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                )
              else if (widget.openCamera)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: ColoredBox(
                      color: Colors.black,
                      child: _source != null
                          ? _source!.buildPreview(context)
                          : Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  _cameraError ?? (_opening ? 'Kamera açılıyor…' : 'Kamera kapalı.'),
                                  style: const TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              CommandGrid(header: 'Tarama', items: [
                ExamCmd('Taramayı başlat', Icons.play_arrow,
                    _flow.auto ? _flow.autoGo : (_flow.busy ? null : _scan), primary: true),
                ExamCmd('Otomatik tarama', Icons.autorenew, _flow.busy ? null : () => runCommand(ExamCommand.auto)),
                ExamCmd('PDF\'i gönder', Icons.picture_as_pdf_outlined, _flow.busy ? null : _sendPdf),
                ExamCmd('Durdur', Icons.stop, _flow.busy ? _flow.stop : null, danger: true),
                ExamCmd('Cevapları yeniden oku', Icons.replay, _flow.busy || rows.isEmpty ? null : _flow.repeat),
                ExamCmd('Sustur', Icons.volume_off_outlined, () => s.stopSpeaking()),
                ExamCmd('Yeni test', Icons.add, _flow.busy ? null : _flow.clear),
              ]),
              CommandGrid(header: 'Komutlar', items: [
                ExamCmd('Soruyu çek', Icons.photo_camera_outlined,
                    _flow.busy ? null : () => runCommand(ExamCommand.capture), key: const Key('examCapture')),
                ExamCmd('Soruyu sesle oku', Icons.mic_none,
                    _flow.busy ? null : () => runCommand(ExamCommand.dictate), key: const Key('examDictate')),
                ExamCmd('Ne duydun', Icons.hearing, _flow.busy ? null : () => runCommand(ExamCommand.heard)),
                ExamCmd('Son soruyu sil', Icons.backspace_outlined,
                    _flow.busy || rows.isEmpty ? null : () => runCommand(ExamCommand.deleteLast)),
                ExamCmd('Numarayı düzelt', Icons.format_list_numbered,
                    _flow.busy || rows.isEmpty ? null : () => runCommand(ExamCommand.renumber)),
                ExamCmd('Soru sil', Icons.delete_outline,
                    _flow.busy || rows.isEmpty ? null : () => runCommand(ExamCommand.deleteNumber)),
                ExamCmd('Cevapları tekrarla', Icons.playlist_play,
                    _flow.busy || rows.isEmpty ? null : () => runCommand(ExamCommand.review)),
                ExamCmd('Son cevabı tekrarla', Icons.repeat_one,
                    _flow.busy || rows.isEmpty ? null : () => runCommand(ExamCommand.last)),
                ExamCmd('Cevapsız sorular', Icons.help_outline,
                    _flow.busy || rows.isEmpty ? null : () => runCommand(ExamCommand.missing)),
                if (_flow.session.section > 0)
                  ExamCmd('Bölümü tamamla', Icons.done_all, _flow.busy ? null : () => runCommand(ExamCommand.endSection)),
                ExamCmd('Paragrafı çek', Icons.article_outlined,
                    _flow.busy ? null : () => runCommand(ExamCommand.named, name: 'capture_passage')),
                ExamCmd('Kadraj kontrolü', Icons.crop_free, () => runCommand(ExamCommand.named, name: 'view_check')),
                ExamCmd('Deneme çekimi', Icons.videocam_outlined,
                    _flow.busy ? null : () => runCommand(ExamCommand.named, name: 'trial')),
                if (_flow.session.pending.isNotEmpty)
                  ExamCmd('Bekleyenleri gönder (${_flow.session.pending.length})', Icons.cloud_upload_outlined,
                      _flow.busy ? null : () => runCommand(ExamCommand.named, name: 'resend')),
                ExamCmd('Genel rapor', Icons.assessment_outlined, () => runCommand(ExamCommand.named, name: 'report:general')),
                ExamCmd('Testi bitir', Icons.flag_outlined, _flow.busy ? null : () => runCommand(ExamCommand.end)),
              ]),
              if (rows.isEmpty && !_flow.busy)
                Padding(
                  key: const Key('examDisabledNote'),
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text.rich(
                    const TextSpan(children: [
                      TextSpan(text: 'Soluk düğmeler şimdilik çalışmaz: '),
                      TextSpan(text: 'Durdur', style: TextStyle(fontWeight: FontWeight.w600)),
                      TextSpan(text: ' yalnız tarama sürerken; cevaplarla ilgili düğmeler testte en az bir cevap olunca açılır.'),
                    ]),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (_flow.menu != null)
                Card(
                  key: const Key('examMenu'),
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_flow.menu!.text),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final option in _flow.menu!.options)
                              FilledButton.tonal(
                                onPressed: () => _flow.reply(option),
                                child: Text(_replyLabels[option] ?? option),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (_flow.session.section > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${_flow.session.section}. bölüm (${_flow.session.sectionPlan.length} bölümden)'
                    '${_flow.session.sectionQuestions > 0 ? ' · bu bölümde ${_flow.session.sectionQuestions} soru' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                )
              else if (_flow.session.finished)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Test tamamlandı; yeni tarama yeni sınavı başlatır.', style: theme.textTheme.bodySmall),
                ),
              if (_flow.session.hasPassage)
                Padding(
                  key: const Key('examPassage'),
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Ortak paragraf kayıtlı: ${_flow.session.passageAll.join(', ')} numaralı sorular için.', style: theme.textTheme.bodySmall),
                ),
              if (s.stt != null && s.settings.examVoiceCommands)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Sesli komutlar: “taramayı başlat”, “durdur”, “PDF gönder”, “tekrar oku”, “yeni test”, “durum”, '
                    '“cevapları tekrarla”, “son cevabı tekrarla”, “beşinci sorunun cevabını tekrarla”, “cevapsız soruları söyle”, '
                    '“bölümü tamamla”, “testi bitir”, “otomatik başlat”, “yardım”, “bir daha söyle”, “soruyu çek”, “soru oku”, “ne duydun”, “son soruyu sil”, “numarayı düzelt”, “soru sil”.'
                    '${_heard.isEmpty ? '' : ' Duyulan: $_heard'}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              Text('Cevaplar (sıradaki soru: ${_flow.session.expected})', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Text('Henüz cevap yok.', style: theme.textTheme.bodyMedium)
              else
                Card(
                  child: Column(
                    children: [
                      for (final r in rows)
                        ListTile(
                          dense: true,
                          leading: Text(
                            r.other > 0 ? 'B${r.other}·${r.number}' : '${r.number}',
                            style: theme.textTheme.titleMedium,
                          ),
                          title: Text(r.option.isNotEmpty ? r.option : r.raw),
                          subtitle: Text([
                            if (r.text.isNotEmpty) r.text,
                            '${r.origin} · ${r.model} · ${r.time}',
                          ].join('\n')),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 22),
              // Sesli Kontrol düzeni: bölümün öteki ekranları (Soru Çöz) ana ekranın altındaki satırlardan açılır
              const ShellLinks(),
              if (kSingleModule) GuardGroup(services: s),
            ],
          );
        },
      ),
    );
  }
}

/// Sınav ekranının bir komutu: simge ve kısa ad; [onTap] boşsa düğme soluk (o an çalışmaz).
class ExamCmd {
  const ExamCmd(this.label, this.icon, this.onTap, {this.key, this.primary = false, this.danger = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Key? key;

  /// Ana komut (mavi dolgulu).
  final bool primary;

  /// Çalışırken kırmızı simge (Durdur).
  final bool danger;
}

/// Komutlar iki sütunda: solda simge, yanında küçük yazıyla adı. Aynı satırdaki iki düğme aynı boydadır; uzun ad ya da büyük yazı
/// tipi düğmeyi uzatır (yazı kesilmez, taşmaz). iPhone 12 mini (375 nokta) ve daha dar Samsung ekranlarında da sığar.
class CommandGrid extends StatelessWidget {
  const CommandGrid({super.key, this.header, required this.items});
  final String? header;
  final List<ExamCmd> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = 8.0;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _CmdTile(items[i])),
              const SizedBox(width: gap),
              Expanded(child: i + 1 < items.length ? _CmdTile(items[i + 1]) : const SizedBox.shrink()),
            ],
          ),
        ),
      ));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(trUpper(header!), style: theme.textTheme.bodySmall),
          ),
        ...rows,
      ],
    );
  }
}

class _CmdTile extends StatelessWidget {
  const _CmdTile(this.cmd);
  final ExamCmd cmd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final on = cmd.onTap != null;
    final scheme = theme.colorScheme;
    final accent = cmd.danger ? scheme.error : scheme.primary;
    final filled = cmd.primary && on;
    final faded = theme.disabledColor;
    final background = filled ? accent : (theme.cardTheme.color ?? scheme.surface);
    final iconColor = filled ? Colors.white : (on ? accent : faded);
    final textColor = filled ? Colors.white : (on ? scheme.onSurface : faded);
    return Semantics(
      button: true,
      enabled: on,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: cmd.key,
          borderRadius: BorderRadius.circular(10),
          onTap: cmd.onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                children: [
                  Icon(cmd.icon, size: 20, color: iconColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cmd.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.2,
                        color: textColor,
                        fontWeight: filled ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
