import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../camera/camera_source.dart';
import '../sinav/exam_flow.dart';
import 'app_guard.dart';
import 'main_shell.dart';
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

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  late final ExamFlow _flow = widget.flow ?? ExamFlow(widget.services);
  CameraSource? _source;
  bool _opening = false;
  String? _cameraError;

  AppServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    MainShell.active.addListener(_onTab);
    _onTab();
  }

  @override
  void dispose() {
    MainShell.active.removeListener(_onTab);
    unawaited(_closeCamera());
    if (widget.flow == null) _flow.dispose();
    super.dispose();
  }

  /// Kamera yalnız bu sekme görünürken açık tutulur (Soru Çöz'ün kamerasıyla çakışmasın).
  void _onTab() {
    if (!widget.openCamera) return;
    if (MainShell.active.value == 'sinav') {
      unawaited(_openCamera());
    } else if (!_flow.busy) {
      unawaited(_closeCamera());
    }
  }

  Future<void> _openCamera() async {
    if (_source != null || _opening) return;
    _opening = true;
    final source = createCameraSource(s.settings.camera, detailed: true);
    try {
      await source.open();
      _source = source;
      _cameraError = null;
    } catch (e) {
      _cameraError = friendlyError(e);
      try {
        await source.close();
      } catch (_) {}
    }
    _opening = false;
    if (mounted) setState(() {});
  }

  Future<void> _closeCamera() async {
    final source = _source;
    _source = null;
    if (source == null) return;
    try {
      await source.close();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _scan() async {
    await _openCamera();
    final source = _source;
    if (source == null) {
      _snack(_cameraError ?? 'Kamera görüntüsü yok. Ayarlar > Sınav > Kamera seçimini denetleyin.');
      return;
    }
    await _flow.startScan(source.captureJpeg);
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sınav'),
        actions: [
          IconButton(tooltip: 'Ekranı kilitle', icon: const Icon(Icons.lock_outline), onPressed: AppGuard.lock),
        ],
      ),
      body: ListenableBuilder(
        listenable: _flow,
        builder: (context, _) {
          final rows = _flow.session.rows;
          final scanning = _flow.phase == ExamPhase.scanning;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_flow.status, style: theme.textTheme.titleMedium),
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
              if (widget.openCamera)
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _flow.busy ? null : _scan,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Taramayı başlat'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _flow.busy ? _flow.stop : null,
                    icon: const Icon(Icons.stop),
                    label: const Text('Durdur'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _flow.busy || rows.isEmpty ? null : _flow.repeat,
                    icon: const Icon(Icons.replay),
                    label: const Text('Cevapları yeniden oku'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => s.stopSpeaking(),
                    icon: const Icon(Icons.volume_off_outlined),
                    label: const Text('Sustur'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _flow.busy ? null : _flow.clear,
                    icon: const Icon(Icons.add),
                    label: const Text('Yeni test'),
                  ),
                ],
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
            ],
          );
        },
      ),
    );
  }
}
