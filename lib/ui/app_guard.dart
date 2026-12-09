import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/system_channel.dart';

/// Koruma katmanı (eski Sesli Kontrol'deki üç özellik):
///  * Dokunma kilidi: açıkken ekrandaki bütün dokunuşlar kapalıdır; program, ses ve tarama
///    çalışmaya devam eder. Yalnız tek düğmeye 3 saniye basılı tutunca açılır. Android'de
///    ayrıca ekran sabitlenir (Ana ekran / Son uygulamalar çalışmaz).
///  * Kapanma engeli: program yalnız "Programı kapat" düğmesiyle kapanır.
///  * Kapanınca yeniden açma: program bilerek kapatılmadıysa telefonun otomasyonu yeniden açar
///    (iPhone: "Yeniden açılsın mı" eylemi bu bayrağı okur).
class AppGuard {
  /// Dokunma kilidi açık mı.
  static final ValueNotifier<bool> locked = ValueNotifier<bool>(false);

  static Future<void> lock() async {
    locked.value = true;
    await SystemChannel.keepScreenOn(true);
    await SystemChannel.lockTask(true);
  }

  static Future<void> unlock() async {
    locked.value = false;
    await SystemChannel.lockTask(false);
  }

  /// "Programı kapat": bilerek kapatma (yeniden açılmaz).
  static Future<void> closeApp(AppServices s) async {
    try {
      await s.settings.setReopenAllowed(false);
      await s.stopSpeaking();
    } catch (_) {}
    locked.value = false;
    await SystemChannel.exitApp();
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
  static const _hold = Duration(seconds: 3);
  Timer? _timer;
  bool _holding = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppGuard.locked.addListener(_changed);
    unawaited(_markOpen());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppGuard.locked.removeListener(_changed);
    _timer?.cancel();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Program öne geldi: bilerek kapatılmadıkça yeniden açılabilir.
  Future<void> _markOpen() async {
    try {
      await widget.services.settings.setReopenAllowed(widget.services.settings.closeGuard);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_markOpen());
  }

  void _down() {
    _timer?.cancel();
    setState(() => _holding = true);
    _timer = Timer(_hold, () {
      _holding = false;
      unawaited(AppGuard.unlock());
    });
  }

  void _up() {
    _timer?.cancel();
    if (mounted && _holding) setState(() => _holding = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!AppGuard.locked.value) return widget.child;
    final dim = widget.services.settings.dimOnLock;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AbsorbPointer(
            absorbing: false,
            child: Material(
              color: dim ? Colors.black.withValues(alpha: 0.92) : Colors.black.withValues(alpha: 0.35),
              child: SafeArea(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Ekran kilitli. Program çalışmaya devam ediyor.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Listener(
                      onPointerDown: (_) => _down(),
                      onPointerUp: (_) => _up(),
                      onPointerCancel: (_) => _up(),
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _holding ? Colors.white24 : Colors.white10,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white38),
                        ),
                        child: Text(
                          _holding ? 'Basılı tutun…' : 'Kilidi açmak için 3 saniye basılı tutun',
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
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
