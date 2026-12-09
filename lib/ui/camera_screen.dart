import 'package:flutter/material.dart';

import '../app_services.dart';
import '../camera/camera_source.dart';
import '../camera/frame_gate.dart';
import '../rag/cloud_engines.dart';
import 'widgets.dart';

/// İki okuma aynı sayfa mı: kelimelerin çoğu ortaksa aynı sayılır (seri okumada
/// cevaplanmış soru yeniden sorulmasın).
bool sameCameraPage(String a, String b) {
  if (a.trim().isEmpty || b.trim().isEmpty) return false;
  Set<String> words(String t) =>
      t.toLowerCase().split(RegExp(r'[^0-9a-zçğıöşü]+')).where((w) => w.length > 2).toSet();
  final x = words(a);
  final y = words(b);
  if (x.isEmpty || y.isEmpty) return false;
  final smaller = x.length < y.length ? x.length : y.length;
  return x.intersection(y).length / smaller >= 0.7;
}

/// Ayarlarda seçili kamerayı açar; en net kareyi seçip telefonda OCR yapar ve
/// okunan metni çağıran ekrana döndürür. Seri okuma açıkken (varsayılan) kullanıcı
/// hiçbir düğmeye basmaz: görüntü sabitlenince okunur, [previous] sorusundan farklıysa
/// kendiliğinden sorulur. Kapalıyken "Bak ve oku" / "Bununla sor" düğmeleri kullanılır.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.services, this.previous = ''});
  final AppServices services;

  /// Bir önce sorulan sorunun metni (seri okumada aynı sayfa yeniden sorulmaz).
  final String previous;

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

  /// Seri okuma açık mı (kendiliğinden oku ve sor).
  late bool _auto = widget.services.settings.serialCamera;
  bool _looping = false;
  bool _popped = false;
  String? _note;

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
    if (mounted && _auto && _error == null) _autoLoop();
  }

  /// Seri okuma: sayfa sabitlenince kendiliğinden okur; öncekinden farklı bir soru
  /// görünce kendiliğinden sorar (ekran kapanır, cevap okunur, kamera yeniden açılır).
  Future<void> _autoLoop() async {
    if (_looping) return;
    _looping = true;
    try {
      while (mounted && _auto && !_popped) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted || !_auto || _popped) break;
        if (_reading || _opening) continue;
        await _read();
        if (!mounted || !_auto || _popped) break;
        final text = (_text ?? '').trim();
        if (text.length < 25) {
          setState(() => _note = 'Soru bekleniyor: kamerayı soruya tut ve sabit dur.');
          continue;
        }
        if (sameCameraPage(text, widget.previous)) {
          setState(() => _note = 'Bu soru cevaplandı. Yeni soruya geçince kendiliğinden okunur.');
          await Future<void>.delayed(const Duration(milliseconds: 900));
          continue;
        }
        _popped = true;
        Navigator.pop(context, text);
      }
    } finally {
      _looping = false;
    }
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
          SwitchListTile(
            dense: true,
            title: const Text('Seri okuma (kendiliğinden oku ve sor)'),
            subtitle: Text(_auto
                ? (_note ?? 'Kamerayı soruya tut; görüntü sabitlenince kendiliğinden okunur ve sorulur.')
                : 'Kapalı: "Bak ve oku" ve "Bununla sor" düğmeleriyle.'),
            value: _auto,
            onChanged: (v) async {
              await widget.services.settings.setSerialCamera(v);
              if (!mounted) return;
              setState(() {
                _auto = v;
                _note = null;
              });
              if (v) _autoLoop();
            },
          ),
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
                      onPressed: ((text ?? '').trim().isEmpty && !(_vision && _captured))
                          ? null
                          : () {
                              _popped = true;
                              Navigator.pop(context, text ?? '');
                            },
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
