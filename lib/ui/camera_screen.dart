import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../audio/stt_service.dart';
import '../camera/camera_source.dart';
import '../camera/frame_gate.dart';
import '../camera/question_split.dart';
import 'widgets.dart';

/// Ayarlarda seçili kamerayı açar; "Bak ve oku" ile en net kareyi seçip
/// telefonda OCR yapar. Sayfadaki soruları ayırır: tek tam soru varsa onu,
/// birden çoksa kullanıcının (dokunarak ya da sesle) seçtiğini; soru kesikse
/// kamerayı nereye kaydıracağını söyler. Seçilen metni çağıran ekrana döndürür.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late final CameraSource _source = createCameraSource(widget.services.settings.camera);
  final _gate = FrameGate(attempts: 4);
  String? _error;
  String? _text;
  String? _hint;
  bool _opening = true;
  bool _reading = false;
  bool _listening = false;

  Uint8List? _photo;
  double _w = 1, _h = 1;
  List<QuestionCandidate> _found = const [];
  List<QuestionCandidate> _choices = const [];
  int? _selected;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    // Kamera ve yazı tanıma telefonda çok bellek ister; dil modeli ve diğer modeller
    // bellekten çıkarılır (ilk soruda yeniden yüklenir). Bellek yetersizliğinden
    // uygulamanın kapanmasını önler.
    try {
      await widget.services.releaseModels();
    } catch (_) {}
    try {
      await _source.open();
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _opening = false);
  }

  @override
  void dispose() {
    unawaited(widget.services.tts?.stop());
    _source.close();
    super.dispose();
  }

  Future<void> _read() async {
    await widget.services.tts?.stop();
    setState(() {
      _reading = true;
      _text = null;
      _hint = null;
      _photo = null;
      _found = const [];
      _choices = const [];
      _selected = null;
    });
    try {
      final jpeg = await _gate.pickBest(_source.captureJpeg);
      if (jpeg == null) {
        _text = '';
        _error = 'Kare alınamadı. Kamerayı sabit tut ve tekrar dene.';
      } else {
        final r = await widget.services.ocr.readImageLines(jpeg);
        _error = r.text.trim().isEmpty ? 'Görüntüde okunabilir yazı bulunamadı.' : null;
        _photo = jpeg;
        _w = r.width;
        _h = r.height;
        _found = splitQuestions(r.lines, width: r.width, height: r.height);
        _choices = _found.where((c) => c.complete).toList();
        if (_found.isEmpty) {
          _text = r.text;
        } else if (_choices.length == 1) {
          _selected = 0;
          _text = _choices.first.text;
        } else if (_choices.length > 1) {
          _hint = 'Sayfada ${_choices.length} soru var. Hangisini çözeyim? Soruya ya da aşağıdaki düğmeye dokun.';
          _text = '';
        } else {
          final cutBottom = _found.any((c) => c.cutBottom);
          _hint = cutBottom
              ? 'Soru alttan kesik görünüyor (şıklar eksik). Kamerayı biraz aşağı kaydırıp yeniden oku.'
              : 'Soru üstten kesik görünüyor. Kamerayı biraz yukarı kaydırıp yeniden oku.';
          // En uzun parça yine de kullanılabilir.
          final best = (List<QuestionCandidate>.of(_found)..sort((a, b) => b.text.length.compareTo(a.text.length))).first;
          _text = best.text;
        }
      }
    } catch (e) {
      _error = 'Okuma hatası: ${friendlyError(e)}';
    }
    if (mounted) setState(() => _reading = false);
    if (_choices.length > 1) {
      unawaited(_askWhich());
    } else if (_hint != null) {
      unawaited(widget.services.tts?.speak(_hint!).catchError((Object _) {}));
    }
  }

  /// Birden çok soru: sesli sorar, cevabı dinler ("on üç", "ikincisi", "sonuncu").
  Future<void> _askWhich() async {
    final s = widget.services;
    final tts = s.tts, stt = s.stt;
    if (tts == null || stt == null) return;
    final numbered = _choices.where((c) => c.number != null).map((c) => '${c.number}').toList();
    final prompt = numbered.length == _choices.length
        ? 'Sayfada ${numbered.join(', ')} numaralı sorular var. Hangisini çözeyim?'
        : 'Sayfada ${_choices.length} soru var. Hangisini çözeyim? Birinci, ikinci gibi söyleyebilirsin.';
    try {
      await tts.speak(prompt);
      if (!mounted || _selected != null || _choices.length < 2) return;
      setState(() => _listening = true);
      final mic = await s.resolveMic();
      final r = await stt.listenOnce(device: mic?.device);
      if (!mounted) return;
      setState(() => _listening = false);
      if (_selected != null) return; // bu arada dokunarak seçildi
      final i = r.outcome == SttOutcome.text ? pickByVoice(r.text, _choices) : null;
      if (i != null) {
        _select(i);
        await tts.speak('${_choices[i].label} seçildi.');
      } else {
        await tts.speak('Anlayamadım. Soruya dokunarak seçebilirsin.');
      }
    } catch (_) {
      if (mounted) setState(() => _listening = false);
    }
  }

  void _select(int i) {
    setState(() {
      _selected = i;
      _text = _choices[i].text;
      _hint = null;
    });
  }

  void _tapPhoto(Offset p, Size box) {
    final x = p.dx / box.width * _w, y = p.dy / box.height * _h;
    for (var i = 0; i < _choices.length; i++) {
      final c = _choices[i];
      if (x >= c.left - 20 && x <= c.right + 20 && y >= c.top - 20 && y <= c.bottom + 20) {
        unawaited(widget.services.tts?.stop());
        _select(i);
        return;
      }
    }
  }

  Widget _photoView() {
    final photo = _photo!;
    return Center(
      child: AspectRatio(
        aspectRatio: _w / _h,
        child: LayoutBuilder(
          builder: (context, c) => GestureDetector(
            onTapUp: (d) => _tapPhoto(d.localPosition, c.biggest),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(photo, fit: BoxFit.fill, gaplessPlayback: true),
                CustomPaint(
                  painter: _BoxesPainter(
                    found: _found,
                    choices: _choices,
                    selected: _selected,
                    scaleX: c.biggest.width / _w,
                    scaleY: c.biggest.height / _h,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    final theme = Theme.of(context);
    final showPhoto = _photo != null && _found.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(_source.label),
        actions: [
          if (_photo != null)
            IconButton(
              tooltip: 'Canlı görüntüye dön',
              icon: const Icon(Icons.videocam_outlined),
              onPressed: () => setState(() {
                _photo = null;
                _found = const [];
                _choices = const [];
              }),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ColoredBox(
              color: Colors.black,
              child: _opening
                  ? const Center(child: CircularProgressIndicator())
                  : (_error != null && text == null)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(_error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                          ),
                        )
                      : showPhoto
                          ? _photoView()
                          : _source.buildPreview(context),
            ),
          ),
          if (_hint != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(children: [
                Icon(_listening ? Icons.mic : Icons.info_outline, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(_listening ? 'Dinliyorum… (ör. "on üç" ya da "ikincisi")' : _hint!)),
              ]),
            ),
          if (_choices.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (var i = 0; i < _choices.length; i++)
                  ChoiceChip(
                    label: Text(_choices[i].label),
                    selected: _selected == i,
                    onSelected: (_) {
                      unawaited(widget.services.tts?.stop());
                      _select(i);
                    },
                  ),
              ]),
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
                      label: Text(_photo == null ? 'Bak ve oku' : 'Yeniden oku'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (text ?? '').trim().isEmpty ? null : () => Navigator.pop(context, text),
                      icon: const Icon(Icons.question_answer),
                      label: Text(_hint != null && _choices.length <= 1 ? 'Yine de sor' : 'Bununla sor'),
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

/// Fotoğraf üzerinde bulunan soruların çerçeveleri: tam sorular numaralı, seçilen kalın.
class _BoxesPainter extends CustomPainter {
  _BoxesPainter({
    required this.found,
    required this.choices,
    required this.selected,
    required this.scaleX,
    required this.scaleY,
    required this.color,
  });

  final List<QuestionCandidate> found;
  final List<QuestionCandidate> choices;
  final int? selected;
  final double scaleX, scaleY;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final c in found) {
      final i = choices.indexOf(c);
      final r = Rect.fromLTRB(c.left * scaleX - 4, c.top * scaleY - 4, c.right * scaleX + 4, c.bottom * scaleY + 4);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i >= 0 && i == selected ? 4 : 2
        ..color = i < 0 ? Colors.orange.withValues(alpha: 0.8) : color;
      canvas.drawRect(r, paint);
      final label = i < 0 ? 'yarım' : c.label;
      final tp = TextPainter(
        text: TextSpan(
          text: ' $label ',
          style: TextStyle(color: Colors.white, backgroundColor: i < 0 ? Colors.orange : color, fontSize: 13),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(r.left, (r.top - tp.height).clamp(0, size.height - tp.height).toDouble()));
    }
  }

  @override
  bool shouldRepaint(_BoxesPainter old) => old.selected != selected || old.found != found || old.scaleX != scaleX;
}
