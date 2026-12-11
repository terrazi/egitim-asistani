import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/edition.dart';
import '../core/exam_timer.dart';
import 'exam_screen.dart';
import 'main_shell.dart';
import 'settings_screen.dart';
import 'egitim_home.dart';
import 'shell_nav.dart';

/// "Eğitim Asistanım" ana ekranı: kullanıcı iki modülden birini seçer.
///  - Sınav: soruyu kameradan, sesle ya da yazıyla ver; yapay zeka çözsün.
///  - Eğitim: yapay zeka sana soru sorar, açıklar; kitapların ve bilgi bankan.
/// Eğitim modülü YALNIZ buradan, elle açılır. Zamanlayıcı ([startIn]) yalnız
/// Sınav modülünü doğrudan açabilir.
class ModuleHome extends StatefulWidget {
  const ModuleHome({super.key, required this.services, this.startIn, this.openSettings = false});
  final AppServices services;

  /// Dolu ise ekran açılır açılmaz o modüle girilir (zamanlayıcı: yalnız Sınav).
  final ShellMode? startIn;

  /// İlk kurulumdan sonra Ayarlar açılsın mı (ör. kurulmayı bekleyen kütüphane paketi).
  final bool openSettings;

  @override
  State<ModuleHome> createState() => _ModuleHomeState();
}

class _ModuleHomeState extends State<ModuleHome> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.services.settings.addListener(_onSettings);
    _arm();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Uygulama zamanlayıcının saatinde açıldıysa doğrudan Sınav.
      if (_fireIfDue()) return;
      // Güvenlik: otomatik açılış yalnız Sınav içindir; Eğitim hiçbir zaman kendiliğinden (zamanlayıcıyla) açılmaz.
      // (Tek bölümlü sürümde o bölümün ana ekranı zaten bu ekranın kendisidir.)
      if (kSinav && !kSingleModule && widget.startIn == ShellMode.sinav) {
        _open(ShellMode.sinav);
      } else if (widget.openSettings) {
        _openSettings();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.services.settings.removeListener(_onSettings);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onSettings() {
    _arm();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Arka planda zamanlayıcılar durur: öne gelince yeniden kur ve saati kaçırdıysak aç.
    if (state == AppLifecycleState.resumed) {
      _arm();
      _fireIfDue();
    }
  }

  /// Zamanlayıcıyı bir sonraki saate kurar (ayar kapalıysa kaldırır).
  void _arm() {
    _timer?.cancel();
    _timer = null;
    if (!kSinav) return; // zamanlayıcı yalnız Sınav'ı açar
    final st = widget.services.settings;
    if (!st.examTimerEnabled) return;
    final now = DateTime.now();
    final wait = ExamTimer.nextFire(now, st.examTimerMinutes).difference(now);
    _timer = Timer(wait + const Duration(milliseconds: 300), () {
      _fireIfDue();
      _arm();
    });
  }

  /// Saat geldiyse (ve bugün açılmadıysa) Sınav modülünü doğrudan açar.
  /// Eğitim modülü buradan asla açılmaz.
  bool _fireIfDue() {
    if (!kSinav || !mounted) return false;
    final st = widget.services.settings;
    final now = DateTime.now();
    if (!ExamTimer.due(now, enabled: st.examTimerEnabled, minutes: st.examTimerMinutes, lastFiredDay: st.examTimerFired)) {
      return false;
    }
    unawaited(st.setExamTimerFired(ExamTimer.dayKey(now)));
    // Saat gelince tarama da başlasın (Sınav ekranı kamerayı bekleyip başlatır).
    if (kSinav && st.examTimerAutoscan) {
      ExamScreen.autoScanAt = now;
      ExamScreen.autoScan.value++;
    }
    if (MainShell.openExams > 0) return true; // Sınav zaten açık
    final nav = Navigator.of(context);
    nav.popUntil((r) => r.isFirst);
    nav.push(MaterialPageRoute<void>(builder: (_) => MainShell(services: widget.services, mode: ShellMode.sinav)));
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(const SnackBar(content: Text('Zamanlayıcı: Sınav bölümü açıldı.')));
    return true;
  }

  void _open(ShellMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MainShell(services: widget.services, mode: mode)),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SettingsScreen(services: widget.services)),
    );
    if (mounted) setState(() {}); // model paketi kurulduysa uyarı kalkar
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // Kapanma engeli: geri tuşu programdan çıkmaz; program yalnız "Programı kapat" ile kapanır.
    return PopScope(
      canPop: !widget.services.settings.closeGuard,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Programı kapatmak için "Programı kapat" düğmesini kullanın.')));
      },
      child: _body(context, theme, muted),
    );
  }

  /// Ana ekran (eski iPhone Sesli Kontrol düzeninde): ortalanmış başlık, sağ üstte "Ayarlar", gruplu liste satırları.
  /// Tam sürümde bölüm seçimi (Sınav / Eğitim) ve koruma düğmeleri; tek bölümlü sürümde o bölümün ana ekranı doğrudan buradadır.
  Widget _body(BuildContext context, ThemeData theme, Color muted) {
    if (kSingleModule) {
      return MainShell(services: widget.services, mode: kSinav ? ShellMode.sinav : ShellMode.egitim);
    }
    final st = widget.services.settings;
    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppName),
        actions: [TextButton(key: const Key('home-ayarlar'), onPressed: _openSettings, child: const Text('Ayarlar'))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          ModelPackNotice(services: widget.services, onOpenSettings: _openSettings),
          IosGroup(
            header: 'Hangi bölümü açmak istersin?',
            footer: kSinav && st.examTimerEnabled
                ? 'Zamanlayıcı: Sınav her gün ${ExamTimer.label(st.examTimerMinutes)} saatinde açılır.'
                : null,
            children: [
              if (kSinav)
                IosRow(
                  key: const Key('mod-sinav'),
                  title: 'Sınav',
                  subtitle: 'Soruyu kameradan okut, söyle ya da yaz; yapay zeka çözsün ve cevabı okusun.',
                  icon: Icons.fact_check_outlined,
                  onTap: () => _open(ShellMode.sinav),
                ),
              if (kEgitim)
                IosRow(
                  key: const Key('mod-egitim'),
                  title: 'Eğitim',
                  subtitle: 'Yapay zeka sana soru sorsun, yanlışını açıklasın; kitaplarını ve bilgi bankanı çalış.',
                  icon: Icons.school_outlined,
                  onTap: () => _open(ShellMode.egitim),
                ),
            ],
          ),
          GuardGroup(services: widget.services),
        ],
      ),
    );
  }
}
