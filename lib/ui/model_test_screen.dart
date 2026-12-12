import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../app_services.dart';
import '../core/system_channel.dart';
import '../core/thermal_guard.dart';
import '../rag/cloud_engines.dart' show EngineError;
import '../rag/question_parser.dart';
import '../rag/sure_vote.dart';

/// Sınamadaki bir soru.
class TestItem {
  const TestItem(this.course, this.text, this.key);
  final String course;
  final String text;
  final String key;
}

final RegExp _leadingNumber = RegExp(r'^\s*(?:soru\s*)?\d{1,3}\s*[.)]\s+', caseSensitive: false);

/// Soru havuzu satırlarından (sorular.jsonl biçimi) çoktan seçmeli, cevaplı sorular.
List<TestItem> testItemsFrom(String raw) {
  final out = <TestItem>[];
  for (final line in raw.split('\n')) {
    final l = line.trim();
    if (l.isEmpty) continue;
    try {
      final m = jsonDecode(l) as Map<String, dynamic>;
      final key = (m['answer'] ?? m['cevap'] ?? '').toString().trim().toUpperCase();
      final text = (m['text'] ?? m['soru'] ?? '').toString().replaceFirst(_leadingNumber, '');
      final course = (m['course'] ?? m['ders'] ?? 'Sorular').toString();
      if (!RegExp(r'^[A-E]$').hasMatch(key) || text.isEmpty) continue;
      final q = parseQuestion(text);
      if (q.options.length < 2 || q.option(key) == null || q.kind == QuestionKind.dogruYanlis) continue;
      out.add(TestItem(course, text, key));
    } catch (_) {}
  }
  return out;
}

/// Setten [count] soru: setin başından sonuna eşit aralıklarla (her sınamada aynı sorular).
List<TestItem> spreadSample(List<TestItem> items, int count) {
  if (items.length <= count) return List.of(items);
  return [for (var i = 0; i < count; i++) items[(i * items.length) ~/ count]];
}

/// "Yerel yapay zekayı sına": telefondaki model, cevabı bilinen soruları internetsiz çözer; kaçını doğru bildiği ve soru başına
/// süresi gösterilir. "Güveni de ölç" açıksa her soru şıklar kaydırılarak 5 kez çözülür; "Yalnız emin olduklarını cevapla"
/// ayarlarının her biri için kaç soruya cevap verdiği ve isabeti hesaplanır, en uygun ayar önerilir.
class ModelTestScreen extends StatefulWidget {
  const ModelTestScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<ModelTestScreen> createState() => _ModelTestScreenState();
}

class _Row {
  _Row(this.item, this.letters, this.seconds);
  final TestItem item;
  final List<String?> letters;
  final double seconds;
  String? get first => letters.isEmpty ? null : letters.first;
  bool get correct => first == item.key;
}

class _ModelTestScreenState extends State<ModelTestScreen> {
  AppServices get s => widget.services;

  List<TestItem> _all = const [];
  List<String> _courses = const [];
  String? _course;
  int _count = 20;
  bool _measureSure = false;
  bool _loaded = false;
  bool _running = false;
  bool _stop = false;
  SureVoter? _voter;
  final _rows = <_Row>[];
  int _planned = 0;
  int _runInQuestion = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _stop = true;
    _voter?.stop();
    unawaited(SystemChannel.keepScreenOn(false));
    super.dispose();
  }

  Future<void> _load() async {
    var raw = '';
    try {
      raw = await rootBundle.loadString('assets/quiz/sorular.jsonl');
    } catch (_) {}
    try {
      raw = '$raw\n${await rootBundle.loadString('assets/quiz/kisisel_sorular.jsonl')}';
    } catch (_) {}
    raw = '$raw\n${s.settings.userQuestions}';
    final items = testItemsFrom(raw);
    final courses = ({for (final i in items) i.course}.toList())..sort();
    if (!mounted) return;
    setState(() {
      _all = items;
      _courses = courses;
      _course = courses.isEmpty ? null : courses.first;
      _loaded = true;
    });
  }

  int _countOf(String course) => _all.where((i) => i.course == course).length;

  Future<void> _start() async {
    if (s.solver.llm == null || !s.settings.aiAnswers) {
      _snack("Sınama için telefondaki yapay zeka (dil modeli) gerekli. Model paketini kur ve 'Yapay zeka açıklasın'ı aç.");
      return;
    }
    final course = _course;
    if (course == null) return;
    final items = spreadSample([for (final i in _all) if (i.course == course) i], _count);
    final runs = _measureSure ? sureCalibrationRuns : 1;
    setState(() {
      _rows.clear();
      _planned = items.length;
      _running = true;
      _stop = false;
    });
    await SystemChannel.keepScreenOn(true);
    // Model önce açılır: açılamazsa (ör. boş bellek yetmiyor) her soruya çarpı koymak yerine nedeni gösterilir.
    try {
      await s.solver.llm!.warmUp();
    } catch (e) {
      await SystemChannel.keepScreenOn(false);
      if (!mounted) return;
      setState(() => _running = false);
      await _problem(e is EngineError ? e.message : 'Telefondaki dil modeli açılamadı: $e');
      return;
    }
    if (_stop || !mounted) {
      await SystemChannel.keepScreenOn(false);
      if (mounted) setState(() => _running = false);
      return;
    }
    s.solver.examples?.skipSame = true; // sınanan sorunun kendisi örnek olarak gösterilmez (cevap sızmasın)
    final voter = SureVoter(s.solver);
    _voter = voter;
    for (final item in items) {
      if (_stop || !mounted) break;
      await ThermalGuard.waitUntilCool();
      final q = parseQuestion(item.text);
      final sw = Stopwatch()..start();
      final letters = await voter.letters(q, runs, deep: s.settings.deepThinking, onProgress: (done, n) {
        if (mounted) setState(() => _runInQuestion = done);
      });
      sw.stop();
      if (_stop || !mounted || letters.length < runs) break;
      setState(() {
        _rows.add(_Row(item, letters, sw.elapsedMilliseconds / 1000));
        _runInQuestion = 0;
      });
    }
    s.solver.examples?.skipSame = false;
    await SystemChannel.keepScreenOn(false);
    if (!mounted) return;
    setState(() => _running = false);
    if (_rows.isNotEmpty) await s.settings.setLocalTestSummary('$course: ${_plainLine()}');
  }

  void _stopRun() {
    _stop = true;
    _voter?.stop();
  }

  String _plainLine() {
    final done = _rows.length;
    final correct = _rows.where((r) => r.correct).length;
    final runs = _rows.isEmpty ? 1 : _rows.first.letters.length;
    final secs = done == 0 ? 0.0 : _rows.map((r) => r.seconds).reduce((a, b) => a + b) / done / runs;
    return plainScoreLine(done, correct, secs);
  }

  Future<void> _problem(String message) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Sınama başlatılamadı'),
          content: Text(message),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
        ),
      );

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _use((int, int) choice) async {
    await s.settings.setLocalSure(choice.$1, choice.$2);
    await s.settings.setLocalSureOnly(true);
    _snack('"Yalnız emin olduklarını cevapla" açıldı: ${sureChoiceLabel(choice)}.');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calibrated = _rows.isNotEmpty && _rows.first.letters.length >= sureCalibrationRuns;
    final scores = calibrated ? sureScores([for (final r in _rows) (r.letters, r.item.key)]) : const <SureScore>[];
    final best = calibrated ? recommendSure(scores) : null;
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _snack('Önce sınamayı durdur.');
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Yerel yapay zekayı sına')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              'Telefondaki yapay zeka, cevabı bilinen soruları internetsiz çözer; kaçını doğru bildiği ve soru başına süresi '
              'gösterilir. Sınama Hata defterine bir şey yazmaz. Uzun sürer: telefon şarjdayken çalıştır, ekran açık kalır.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (!_loaded)
              const LinearProgressIndicator()
            else if (_courses.isEmpty)
              const Text('Cevap anahtarlı soru bulunamadı.')
            else ...[
              const Text('Soru seti'),
              DropdownButton<String>(
                value: _course,
                isExpanded: true,
                items: [
                  for (final c in _courses) DropdownMenuItem(value: c, child: Text('$c (${_countOf(c)})', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _running ? null : (v) => setState(() => _course = v),
              ),
              const SizedBox(height: 12),
              const Text('Soru sayısı'),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 10, label: Text('10')),
                  ButtonSegment(value: 20, label: Text('20')),
                  ButtonSegment(value: 50, label: Text('50')),
                ],
                selected: {_count},
                showSelectedIcon: false,
                onSelectionChanged: _running ? null : (v) => setState(() => _count = v.first),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Güveni de ölç'),
                subtitle: const Text('Her soru şıkların yerleri kaydırılarak 5 kez çözülür (5 kat uzun sürer). '
                    '"Yalnız emin olduklarını cevapla" için en uygun ayar önerilir.'),
                value: _measureSure,
                onChanged: _running ? null : (v) => setState(() => _measureSure = v),
              ),
              const SizedBox(height: 8),
              if (_running)
                FilledButton.tonalIcon(icon: const Icon(Icons.stop), label: const Text('Durdur'), onPressed: _stopRun)
              else
                FilledButton.icon(icon: const Icon(Icons.play_arrow), label: const Text('Sınamayı başlat'), onPressed: _start),
            ],
            if (_running || _rows.isNotEmpty) ...[
              const SizedBox(height: 16),
              if (_running) ...[
                LinearProgressIndicator(value: _planned == 0 ? null : _rows.length / _planned),
                const SizedBox(height: 6),
                Text('${_rows.length + 1}. soru çözülüyor'
                    '${_measureSure && _runInQuestion > 0 ? ' ($_runInQuestion/$sureCalibrationRuns)' : ''}…'),
              ],
              const SizedBox(height: 8),
              if (_rows.isNotEmpty) Text(_plainLine(), style: theme.textTheme.titleMedium),
              if (calibrated) ...[
                const SizedBox(height: 12),
                const Text('Yalnız emin olduklarını cevaplasaydı:'),
                const SizedBox(height: 4),
                for (final sc in scores) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sureScoreLine(sc))),
                const SizedBox(height: 8),
                if (!_running && best != null)
                  OutlinedButton(onPressed: () => _use(best), child: Text('Önerilen ayarı kullan: ${sureChoiceLabel(best)}'))
                else if (!_running)
                  Text('Hiçbir ayar cevap verdiği soruların %${(sureTarget * 100).round()}\'ını doğru bilemedi '
                      '(ya da $sureMinAnswered sorudan azına cevap verdi). Bu soru türünde yerel yapay zekaya güvenme.',
                      style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
              for (var i = 0; i < _rows.length; i++)
                Text(
                  '${i + 1}. ${_rows[i].correct ? '✓' : '✗'} verdiği: ${_rows[i].first ?? '—'}, doğrusu: ${_rows[i].item.key}'
                  '${calibrated ? '  (5 çözüm: ${_rows[i].letters.map((l) => l ?? '—').join(' ')})' : ''}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
