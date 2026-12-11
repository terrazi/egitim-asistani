import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/edition.dart';
import '../core/exam_timer.dart';
import 'app_guard.dart';
import 'app_theme.dart';
import 'exam_screen.dart';
import 'main_shell.dart';
import 'settings_screen.dart';
import 'widgets.dart';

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
      if (kSinav && widget.startIn == ShellMode.sinav) {
        _open(ShellMode.sinav);
      } else if (widget.openSettings) {
        _openSettings();
      } else if (kSingleModule) {
        // Tek bölümlü sürüm (yalnız Sınav ya da yalnız Eğitim): program açılınca o bölüm açılır
        _open(kSinav ? ShellMode.sinav : ShellMode.egitim);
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

  Widget _body(BuildContext context, ThemeData theme, Color muted) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const IconBadge(icon: Icons.school_outlined, size: 44),
                      const SizedBox(width: 12),
                      Expanded(child: Text(kAppName, style: theme.textTheme.titleLarge)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(kSingleModule ? 'Hoş geldin' : 'Hangi bölümü açmak istersin?', style: theme.textTheme.headlineSmall),
                  if (kSinav && widget.services.settings.examTimerEnabled) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(Icons.alarm, size: 18, color: muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Zamanlayıcı: Sınav her gün ${ExamTimer.label(widget.services.settings.examTimerMinutes)} saatinde açılır',
                            style: theme.textTheme.bodySmall?.copyWith(color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (widget.services.models == null) ...[
                    const SizedBox(height: 16),
                    Card(
                      color: theme.colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Model paketi kurulu değil',
                              style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onErrorContainer),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Sesli soru, sesli okuma ve telefondaki (internetsiz) yapay zeka bu paketle gelir; '
                              'paket kurulana kadar bunlar çalışmaz. Paket dosyasını telefona indir, sonra kur.',
                              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onErrorContainer),
                            ),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: _openSettings,
                              icon: const Icon(Icons.inventory_2_outlined),
                              label: const Text('Model paketini kur (Ayarlar)'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (kSinav)
                  _ModuleCard(
                    icon: Icons.fact_check_outlined,
                    title: 'Sınav',
                    subtitle: 'Soruyu kameradan okut, söyle ya da yaz; yapay zeka çözsün ve cevabı okusun.',
                    color: AppTheme.sinav,
                    onTap: () => _open(ShellMode.sinav),
                  ),
                  if (kSinav && kEgitim) const SizedBox(height: 14),
                  if (kEgitim)
                  _ModuleCard(
                    icon: Icons.school_outlined,
                    title: 'Eğitim',
                    subtitle: 'Yapay zeka sana soru sorsun, yanlışını açıklasın; kitaplarını ve bilgi bankanı çalış.',
                    color: AppTheme.egitim,
                    onTap: () => _open(ShellMode.egitim),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: AppGuard.lock,
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Ekranı kilitle'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => AppGuard.closeApp(widget.services),
                          icon: const Icon(Icons.power_settings_new),
                          label: const Text('Programı kapat'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: Icon(Icons.tune_outlined, color: muted),
                      title: const Text('Ayarlar'),
                      subtitle: const Text('Yapay zeka firmaları ve modelleri, kamera, zamanlayıcı, ses'),
                      trailing: Icon(Icons.chevron_right, color: muted),
                      onTap: _openSettings,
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

/// Ana ekrandaki bölüm kartı: bölümün rengiyle simge, başlık ve kısa açıklama.
class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = ColorScheme.fromSeed(seedColor: color, brightness: theme.brightness);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: tone.primaryContainer, borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, size: 30, color: tone.onPrimaryContainer),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
