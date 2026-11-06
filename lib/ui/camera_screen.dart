import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../audio/stt_service.dart';
import '../camera/camera_source.dart';
import '../camera/frame_gate.dart';
import '../camera/question_split.dart';
import '../core/voice_commands.dart';
import '../rag/passages.dart';
import '../rag/question_parser.dart';
import 'widgets.dart';

/// Toplu taramanın sonucu: sırayla çözülecek sorular (okuma parçaları eklenmiş).
class ScanResult {
  const ScanResult(this.questions);
  final List<String> questions;
}

/// Ayarlarda seçili kamerayı açar; "Bak ve oku" ile en net kareyi seçip
/// telefonda OCR yapar. Sayfadaki soruları ayırır: tek tam soru varsa onu,
/// birden çoksa kullanıcının (dokunarak ya da sesle) seçtiğini; soru kesikse
/// kamerayı nereye kaydıracağını söyler. Seçilen metni çağıran ekrana döndürür.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.services, this.scanMode = false});
  final AppServices services;

  /// Toplu tarama: sayfalar art arda okunur, sorular biriktirilir, sonra sırayla çözülür.
  final bool scanMode;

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

  // ---- toplu tarama
  late bool _scan = widget.scanMode;
  bool _auto = true;
  int _pages = 0;
  String? _pendingCut;
  String? _lastSpoken;
  Timer? _timer;
  bool _voiceLoop = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    if (_scan) widget.services.scan.queue.clear();
    _open();
  }

  void _startScan() {
    setState(() => _scan = true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_scan && _auto && !_reading && !_opening && mounted && !_closing) unawaited(_read());
    });
    if (!_voiceLoop) unawaited(_voiceCommands());
    unawaited(_speakOnce('Toplu tarama açık. Sayfaları sırayla göster; bitince "çekim bitti" de.'));
  }

  Future<void> _speakOnce(String text) async {
    if (text == _lastSpoken) return;
    _lastSpoken = text;
    try {
      await widget.services.tts?.speak(text);
    } catch (_) {}
  }

  /// Toplu taramada sesli komutlar: "çek", "çekim bitti", "kamerayı kapat"…
  Future<void> _voiceCommands() async {
    final s = widget.services;
    final stt = s.stt;
    if (stt == null) return;
    _voiceLoop = true;
    try {
      while (mounted && _scan && !_closing) {
        await s.tts?.whenIdle();
        if (!mounted || _closing) break;
        final mic = await s.resolveMic();
        final r = await stt.listenOnce(device: mic?.device);
        if (!mounted || _closing) break;
        if (r.outcome != SttOutcome.text) continue;
        final cmd = parseCommand(r.text);
        switch (cmd?.action) {
          case CommandAction.capture:
            if (!_reading) await _read();
          case CommandAction.finishScan:
            // "Kamerayı kapat" / "çekim bitti": soru toplandıysa çözmeye geçilir, yoksa kamera kapanır.
            if (s.scan.queue.isEmpty) {
              _closing = true;
              if (mounted) Navigator.pop(context);
            } else {
              await _finish();
            }
            return;
          case CommandAction.stop || CommandAction.goBack:
            _closing = true;
            if (mounted) Navigator.pop(context);
            return;
          default:
            break;
        }
      }
    } catch (_) {
    } finally {
      _voiceLoop = false;
    }
  }

  Future<void> _finish() async {
    if (_closing) return;
    _closing = true;
    _timer?.cancel();
    final s = widget.services;
    final qs = [for (final q in s.scan.queue) q.text];
    if (qs.isEmpty) {
      await _speakOnce('Henüz soru alamadım.');
      _closing = false;
      return;
    }
    await widget.services.tts?.stop();
    if (mounted) Navigator.pop(context, ScanResult(qs));
  }

  /// Toplu tarama: sayfadaki tam soruları oturuma ekler; sayfa sonunda bölünmüş soruyu birleştirir.
  int _collect() {
    final s = widget.services;
    var added = 0;
    if (_pendingCut != null && _found.isNotEmpty) {
      final first = _found.first;
      if (first.number == null && first.cutTop && first.options > 0) {
        final merged = '${_pendingCut!}\n${first.text}';
        final q = parseQuestion(merged);
        if (q.options.length >= 4 && s.scan.add(s.passages.attach(merged), questionNumber(merged))) added++;
      }
    }
    for (final c in _found.where((c) => c.complete)) {
      if (s.scan.add(s.passages.attach(c.text), c.number)) added++;
    }
    final last = _found.isEmpty ? null : _found.last;
    _pendingCut = last != null && last.cutBottom && last.number != null ? last.text : null;
    return added;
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
    if (mounted && _scan && _error == null) _startScan();
  }

  @override
  void dispose() {
    _closing = true;
    _timer?.cancel();
    widget.services.stt?.stopListening();
    unawaited(widget.services.tts?.stop());
    _source.close();
    super.dispose();
  }

  Future<void> _read() async {
    if (!_scan) await widget.services.tts?.stop();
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
        final all = splitQuestions(r.lines, width: r.width, height: r.height);
        // Okuma parçaları ayrı saklanır; parçaya dayanan sorulara kendiliğinden eklenir.
        final passages = all.where((c) => looksLikePassage(c.text, options: c.options)).toList();
        for (final p in passages) {
          widget.services.passages.add(p.text);
        }
        _found = all.where((c) => !passages.contains(c)).toList();
        _choices = _found.where((c) => c.complete).toList();
        if (_scan) {
          final added = _collect();
          if (added > 0) _pages++; // aynı sayfa yeniden okununca sayılmaz
          final s = widget.services;
          _hint = '$_pages sayfa · ${s.scan.queue.length} soru · ${s.passages.items.length} okuma parçası';
          _text = '';
          if (added > 0) {
            unawaited(_speakOnce('$added yeni soru aldım. Toplam ${s.scan.queue.length}.'));
          } else if (_found.any((c) => c.cutBottom)) {
            unawaited(_speakOnce('Alt kısım kesik, biraz aşağı göster.'));
          }
        } else if (_found.isEmpty && passages.isNotEmpty) {
          _hint = 'Okuma parçası kaydedildi (${passages.first.text.split(RegExp(r'\s+')).length} kelime). '
              'Şimdi bu parçanın sorularını göster.';
          _text = '';
        } else if (_found.isEmpty) {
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
    if (_scan) return;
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
    final showPhoto = _photo != null && _found.isNotEmpty && !_scan;
    final queued = widget.services.scan.queue.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_scan ? 'Toplu tarama' : _source.label),
        actions: [
          if (!_scan && !_opening && _error == null)
            TextButton.icon(
              onPressed: () {
                widget.services.scan.queue.clear();
                _startScan();
              },
              icon: const Icon(Icons.burst_mode_outlined),
              label: const Text('Toplu tara'),
            ),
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
          if (_scan)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Row(children: [
                FilterChip(
                  label: const Text('Otomatik çek'),
                  selected: _auto,
                  onSelected: (v) => setState(() => _auto = v),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Sesle: "çek", "çekim bitti", "kamerayı kapat"', style: TextStyle(fontSize: 12)),
                ),
              ]),
            ),
          if (_choices.length > 1 && !_scan)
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
          if (text != null && text.trim().isNotEmpty && !_scan)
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
                      label: Text(_scan ? 'Sayfayı ekle' : (_photo == null ? 'Bak ve oku' : 'Yeniden oku')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _scan
                        ? FilledButton.tonalIcon(
                            onPressed: queued == 0 ? null : _finish,
                            icon: const Icon(Icons.playlist_play),
                            label: Text('Bitir ve çöz ($queued)'),
                          )
                        : OutlinedButton.icon(
                            onPressed: (text ?? '').trim().isEmpty
                                ? null
                                : () => Navigator.pop(context, widget.services.passages.attach(text!)),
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
