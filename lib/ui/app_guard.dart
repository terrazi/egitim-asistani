import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_services.dart';
import '../core/app_log.dart';
import '../core/system_channel.dart';

/// Koruma katmanı (eski Sesli Kontrol'deki üç özellik):
///  * Dokunma kilidi: açıkken ekrandaki bütün dokunuşlar kapalıdır; program, ses ve tarama
///    çalışmaya devam eder. Yalnız yuvarlak "Kilidi aç" düğmesine 3 saniye basılı tutunca açılır
///    (halka dolar). Android'de ayrıca ekran sabitlenir (Ana ekran / Son uygulamalar çalışmaz).
///  * Kapanma engeli: program yalnız "Programı kapat" ile kapanır: dokununca yuvarlak kırmızı düğme
///    çıkar, 3 saniye basılı tutulunca (halka dolar, geri sayılır) program kapanır.
///  * Kapanınca yeniden açma: program bilerek kapatılmadıysa telefonun otomasyonu yeniden açar
///    (iPhone: "Yeniden açılsın mı" eylemi bu bayrağı okur). Program bir kestirme çalıştırmak için ya da
///    kopyalanan günlüğü yapıştırmak için bilerek ayrılınca yeniden açılmaz; öne gelince bayrak kalkar.
class AppGuard {
  /// Dokunma kilidi açık mı.
  static final ValueNotifier<bool> locked = ValueNotifier<bool>(false);

  /// Basılı tutma süresi (kilidi açma ve programı kapatma; eski Sesli Kontrol'deki gibi 3 sn).
  static const Duration hold = Duration(seconds: 3);

  static AppServices? _services;

  static Future<void> lock() async {
    locked.value = true;
    await SystemChannel.keepScreenOn(true);
    await SystemChannel.lockTask(true);
  }

  static Future<void> unlock() async {
    locked.value = false;
    await SystemChannel.lockTask(false);
  }

  /// Program bilerek başka bir uygulamaya geçiyor (kestirme, günlüğü yapıştırma): telefonun "kapanınca yeniden aç" otomasyonu
  /// programı hemen geri açmasın. Program öne gelince bayrak yeniden kurulur.
  static Future<void> leaving([String reason = 'kestirme çalıştırmak için ayrıldı']) async {
    try {
      await _services?.settings.setReopenAllowed(false, reason: reason);
      AppLog.add('[koruma] program yeniden açılmaz: $reason');
    } catch (_) {}
  }

  /// "Programı kapat" düğmesi: yuvarlak kırmızı düğme çıkar; ona 3 saniye basılı tutulunca program kapanır (Vazgeç ya da dışına
  /// dokunmak kapatmaz).
  static Future<void> confirmClose(BuildContext context, AppServices s) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _CloseHoldDialog(services: s),
    );
  }

  /// Bilerek kapatma (yeniden açılmaz).
  static Future<void> closeApp(AppServices s) async {
    try {
      await s.settings.setReopenAllowed(false, reason: '"Programı kapat" ile bilerek kapatıldı');
      AppLog.add('[koruma] "Programı kapat" ile bilerek kapatıldı (yeniden açılmaz)');
      s.loadGuard.clearMarkers(AppServices.guardedModels); // cevap yarıda kalsa da bellek kapanması sayılmaz
      AppLog.flush();
      await s.stopSpeaking();
    } catch (_) {}
    locked.value = false;
    await SystemChannel.exitApp();
  }
}

/// Eski Sesli Kontrol'ün yuvarlak basılı tutma düğmesi: basılı tutulunca çevresindeki halka [AppGuard.hold] sürede dolar ve
/// [onDone] çağrılır; yarıda bırakılırsa halka geri döner. [onProgress] kalan süreyi göstermek için (0..1).
class HoldCircleButton extends StatefulWidget {
  const HoldCircleButton({
    super.key,
    required this.icon,
    required this.color,
    required this.fill,
    required this.onDone,
    this.activeIcon,
    this.iconColor,
    this.onProgress,
    this.semanticLabel,
    this.diameter = 104,
  });

  final IconData icon;
  final IconData? activeIcon;
  final Color color;
  final Color fill;
  final Color? iconColor;
  final VoidCallback onDone;
  final ValueChanged<double>? onProgress;
  final String? semanticLabel;
  final double diameter;

  @override
  State<HoldCircleButton> createState() => _HoldCircleButtonState();
}

class _HoldCircleButtonState extends State<HoldCircleButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppGuard.hold)
    ..addListener(() => widget.onProgress?.call(_c.value))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        HapticFeedback.mediumImpact();
        widget.onDone();
      }
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down() => _c.forward(from: 0);

  void _up() {
    if (_c.status != AnimationStatus.completed) _c.animateBack(0, duration: const Duration(milliseconds: 150));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      hint: '${AppGuard.hold.inSeconds} saniye basılı tutun',
      child: Listener(
        onPointerDown: (_) => _down(),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _RingPainter(progress: _c.value, color: widget.color, fill: widget.fill),
            child: SizedBox(
              width: widget.diameter,
              height: widget.diameter,
              child: Icon(
                _c.value > 0 && widget.activeIcon != null ? widget.activeIcon : widget.icon,
                size: widget.diameter * 0.32,
                color: widget.iconColor ?? widget.color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.fill});
  final double progress;
  final Color color;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - stroke / 2;
    canvas.drawCircle(center, size.shortestSide / 2, Paint()..color = fill);
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color.withValues(alpha: 0.35));
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.fill != fill;
}

/// "Programı kapat"a dokununca çıkan pencere (eski Sesli Kontrol'deki örtü): açıklama, yuvarlak kırmızı düğme (basılı tutulunca
/// halka dolar, kalan saniye sayılır), Vazgeç.
class _CloseHoldDialog extends StatefulWidget {
  const _CloseHoldDialog({required this.services});
  final AppServices services;

  @override
  State<_CloseHoldDialog> createState() => _CloseHoldDialogState();
}

class _CloseHoldDialogState extends State<_CloseHoldDialog> {
  double _p = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final red = theme.colorScheme.error;
    final total = AppGuard.hold.inSeconds;
    final left = (total - (_p * total)).ceil().clamp(1, total);
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Kapatmak için yuvarlak düğmeye basılı tutun.', textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 18),
              HoldCircleButton(
                key: const Key('hold-close'),
                icon: Icons.power_settings_new,
                color: red,
                fill: red.withValues(alpha: 0.12),
                semanticLabel: 'Programı kapat',
                onProgress: (p) => setState(() => _p = p),
                onDone: () {
                  Navigator.of(context).pop();
                  unawaited(AppGuard.closeApp(widget.services));
                },
              ),
              const SizedBox(height: 8),
              Text(_p > 0 ? 'Kapanıyor… $left' : 'Programı kapat',
                  style: theme.textTheme.titleSmall?.copyWith(color: red, fontSize: 16)),
              Text('$total saniye basılı tutun', style: theme.textTheme.bodySmall),
              const SizedBox(height: 18),
              OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Uygulamanın bütün ekranlarının üstünde durur (MaterialApp.builder).
class AppGuardLayer extends StatefulWidget {
  const AppGuardLayer({super.key, required this.services, required this.child});
  final AppServices services;
  final Widget child;

  @override
  State<AppGuardLayer> createState() => _AppGuardLayerState();
}

class _AppGuardLayerState extends State<AppGuardLayer> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    AppGuard._services = widget.services;
    SystemChannel.beforeLeave = AppGuard.leaving;
    WidgetsBinding.instance.addObserver(this);
    AppGuard.locked.addListener(_changed);
    // iPhone "Yeniden açılsın mı" eylemi için programı arka planda da başlatır: bayrak yalnız program gerçekten öndeyken
    // kalkar (eski Sesli Kontrol'deki gibi), yoksa bilerek kapatılan program bir sonraki kapanışta geri açılırdı.
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) unawaited(_markOpen());
    final st = widget.services.settings;
    AppLog.add('[koruma] kapanma engeli ${st.closeGuard ? 'açık' : 'kapalı'}; '
        '${st.reopenBlock.isEmpty ? 'kapanınca yeniden açılabilir' : 'yeniden açılmaz: ${st.reopenBlock}'}');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppGuard.locked.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Program öne geldi: bilerek kapatılmadıkça yeniden açılabilir.
  Future<void> _markOpen() async {
    try {
      final st = widget.services.settings;
      final was = st.reopenBlock;
      await st.setReopenAllowed(st.closeGuard, reason: 'Kapanma engeli kapalı');
      if (was.isNotEmpty && st.closeGuard) AppLog.add('[koruma] program öne geldi: yeniden açılabilir');
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_markOpen());
  }

  /// Telefon bellek uyarısı verdi: boştaki parçalar bırakılır (çalışan iş durdurulmaz).
  @override
  void didHaveMemoryPressure() {
    unawaited(widget.services.onMemoryPressure());
  }

  @override
  Widget build(BuildContext context) {
    if (!AppGuard.locked.value) return widget.child;
    final dim = widget.services.settings.dimOnLock;
    const white = Colors.white;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            color: dim ? Colors.black.withValues(alpha: 0.92) : Colors.black.withValues(alpha: 0.4),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Spacer(),
                    const Icon(Icons.lock, size: 40, color: white),
                    const SizedBox(height: 10),
                    const Text('Ekran kilitli', style: TextStyle(color: white, fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    const Text(
                      'Ekrana dokunmak bir şey yaptırmaz. Program çalışmaya devam ediyor.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: white, fontSize: 16),
                    ),
                    const Spacer(),
                    HoldCircleButton(
                      key: const Key('hold-unlock'),
                      icon: Icons.lock,
                      activeIcon: Icons.lock_open,
                      color: const Color(0xFF34C759),
                      iconColor: white,
                      fill: Colors.black.withValues(alpha: 0.55),
                      semanticLabel: 'Kilidi aç',
                      onDone: () => unawaited(AppGuard.unlock()),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Kilidi açmak için düğmeye ${AppGuard.hold.inSeconds} saniye basılı tutun',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: white, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
