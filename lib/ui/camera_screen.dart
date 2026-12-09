import 'package:flutter/material.dart';

import '../app_services.dart';
import '../camera/camera_source.dart';
import '../camera/frame_gate.dart';
import '../rag/cloud_engines.dart';
import 'widgets.dart';

/// Ayarlarda seçili kamerayı açar; "Bak ve oku" ile en net kareyi seçip
/// telefonda OCR yapar. Okunan metni çağıran ekrana döndürür.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late final CameraSource _source = createCameraSource(widget.services.settings.camera, detailed: _vision);
  // Kare yapay zekaya görüntü olarak gidecekse daha büyük tutulur (uzun kenar 1920 piksel).
  late final _gate = FrameGate(maxSide: _vision ? 1920 : 1280);
  String? _error;
  String? _text;
  bool _opening = true;
  bool _reading = false;
  bool _captured = false;

  /// Sınav için işaretli (görüntüyü kendisi okuyan) model var mı?
  bool get _vision => widget.services.activeModels(AiScope.sinav).isNotEmpty;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      await _source.open();
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _opening = false);
  }

  @override
  void dispose() {
    _source.close();
    super.dispose();
  }

  Future<void> _read() async {
    setState(() {
      _reading = true;
      _text = null;
      _captured = false;
    });
    widget.services.lastCapture = null;
    try {
      final jpeg = await _gate.pickBest(_source.captureJpeg);
      if (jpeg == null) {
        _text = '';
        _error = 'Kare alınamadı. Kamerayı sabit tut ve tekrar dene.';
      } else {
        widget.services.lastCapture = jpeg;
        _captured = true;
        _text = await widget.services.ocr.readImageBytes(jpeg);
        _error = (_text ?? '').trim().isEmpty
            ? (_vision ? 'Telefon yazıyı okuyamadı; kare seçili yapay zekaya görüntü olarak gönderilebilir.' : 'Görüntüde okunabilir yazı bulunamadı.')
            : null;
      }
    } catch (e) {
      _error = 'Okuma hatası: ${friendlyError(e)}';
    }
    if (mounted) setState(() => _reading = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    return Scaffold(
      appBar: AppBar(title: Text(_source.label)),
      body: Column(
        children: [
          Expanded(
            child: ColoredBox(
              color: Colors.black,
              child: _opening
                  ? const Center(child: CircularProgressIndicator())
                  : (_error != null && text == null)
                      ? Center(child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                        ))
                      : _source.buildPreview(context),
            ),
          ),
          if (text != null && text.trim().isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 180),
              padding: const EdgeInsets.all(12),
              child: SingleChildScrollView(child: Text(text)),
            ),
          if (_error != null && text != null)
            Padding(padding: const EdgeInsets.all(8), child: Text(_error!)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _opening || _reading ? null : _read,
                      icon: _reading
                          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.document_scanner),
                      label: const Text('Bak ve oku'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: ((text ?? '').trim().isEmpty && !(_vision && _captured)) ? null : () => Navigator.pop(context, text ?? ''),
                      icon: const Icon(Icons.question_answer),
                      label: const Text('Bununla sor'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
