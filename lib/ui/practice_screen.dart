import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/system_channel.dart';
import '../rag/exam_methods.dart';
import '../rag/mistakes.dart';
import '../rag/practice.dart';
import 'widgets.dart';

/// Alıştırma: cevap anahtarlı bir test dosyasını asistana çözdürür; yanlışların
/// nedenini çıkarıp Hata defterine yazar. Asistan bu dersleri aynı türden
/// sorularda kullanır. Uzun sürer: telefon şarjdayken çalıştırılması önerilir.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  AppServices get s => widget.services;

  String? _fileName;
  List<PracticeItem> _items = const [];
  bool _learn = true;
  bool _reading = false;
  PracticeRunner? _runner;
  final _outcomes = <PracticeOutcome>[];
  StreamSubscription<PracticeOutcome>? _sub;

  bool get _running => _sub != null;

  @override
  void dispose() {
    _runner?.stop();
    _sub?.cancel();
    unawaited(SystemChannel.keepScreenOn(false));
    super.dispose();
  }

  Future<void> _pick() async {
    ({String path, String name, String ext})? picked;
    try {
      picked = await SystemChannel.pickDocument();
    } catch (e) {
      _snack('Dosya seçilemedi: ${friendlyError(e)}');
    }
    if (picked == null) return;
    if (!{'pdf', 'docx', 'txt', 'jsonl', 'json'}.contains(picked.ext)) {
      _snack('Bu dosya türü desteklenmiyor. Metin (.txt), Word (.docx) ya da PDF seç.');
      return;
    }
    setState(() => _reading = true);
    try {
      final text = await s.ingestor.readAllText(picked.path, picked.ext);
      final items = parsePractice(text);
      setState(() {
        _fileName = picked!.name;
        _items = items;
        _outcomes.clear();
      });
      if (items.isEmpty) {
        _snack('Dosyada cevap anahtarı olan soru bulunamadı. Biçim için sayfadaki açıklamaya bak.');
      }
    } catch (e) {
      _snack('Dosya okunamadı: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _start() async {
    if (s.solver.llm == null || !s.settings.aiAnswers) {
      _snack('Alıştırma için yapay zeka (dil modeli) gerekli. Ayarlar\'dan açık olduğunu kontrol et.');
      return;
    }
    final runner = PracticeRunner(
      solver: s.solver,
      teach: ({required String text, required String heading}) => s.ingestor.teach(text: text, heading: heading),
    );
    _runner = runner;
    _outcomes.clear();
    await SystemChannel.keepScreenOn(true);
    setState(() {
      _sub = runner.run(_items, learn: _learn, deep: s.settings.deepThinking).listen(
        (o) => setState(() => _outcomes.add(o)),
        onDone: _finished,
        onError: (Object e) {
          _snack('Alıştırma durdu: ${friendlyError(e)}');
          _finished();
        },
      );
    });
  }

  void _stop() {
    _runner?.stop();
    _sub?.cancel();
    _finished();
  }

  void _finished() {
    unawaited(SystemChannel.keepScreenOn(false));
    if (mounted) setState(() => _sub = null);
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = _outcomes.length;
    final correct = _outcomes.where((o) => o.correct).length;
    final byType = <ExamType?, List<int>>{};
    for (final o in _outcomes) {
      final c = byType.putIfAbsent(o.type, () => [0, 0]);
      c[1]++;
      if (o.correct) c[0]++;
    }
    final avg = done == 0 ? 0 : _outcomes.map((o) => o.seconds).reduce((a, b) => a + b) / done;
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _snack('Önce alıştırmayı durdur.');
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Alıştırma')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              'Cevap anahtarı olan bir test dosyası seç (deneme sınavı, test kitabı). Asistan soruları tek tek çözer, '
              'anahtarla karşılaştırır; yanlış yaptığı sorunun doğru cevabının nedenini çıkarıp Hata defterine yazar ve '
              'aynı türden sorularda bu hatayı tekrarlamamak için kullanır.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Dosya biçimi: soruların başında numara (1. ya da 1) ), şıklar A) … E) ve ya her sorunun altında '
              '"Cevap: C" ya da dosyanın sonunda "CEVAP ANAHTARI" başlığıyla "1-C 2-A 3-D …". Uzun sürer; telefon '
              'şarjdayken çalıştır, ekran açık kalır.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: _running || _reading ? null : _pick,
              icon: _reading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.upload_file),
              label: Text(_reading ? 'Okunuyor…' : 'Soru dosyası seç (TXT, Word, PDF)'),
            ),
            if (_fileName != null) ...[
              const SizedBox(height: 12),
              Text('$_fileName: ${_items.length} cevap anahtarlı soru bulundu.', style: theme.textTheme.titleSmall),
            ],
            if (_items.isNotEmpty) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Yanlışlardan öğren'),
                subtitle: const Text('Yanlış çözülen sorunun nedenini çıkarıp Hata defterine yazar.'),
                value: _learn,
                onChanged: _running ? null : (v) => setState(() => _learn = v),
              ),
              const SizedBox(height: 8),
              _running
                  ? OutlinedButton.icon(onPressed: _stop, icon: const Icon(Icons.stop), label: const Text('Durdur'))
                  : FilledButton.icon(
                      onPressed: _start,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(_outcomes.isEmpty ? 'Başlat' : 'Yeniden başlat'),
                    ),
            ],
            if (_running || _outcomes.isNotEmpty) ...[
              const SizedBox(height: 20),
              LinearProgressIndicator(value: _items.isEmpty ? 0 : done / _items.length),
              const SizedBox(height: 8),
              Text(
                '${_running ? 'Çözülüyor' : 'Bitti'}: $done/${_items.length} soru · doğru $correct'
                '${done == 0 ? '' : ' (%${(100 * correct / done).round()})'} · soru başına ${avg.toStringAsFixed(0)} sn',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              for (final e in byType.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(child: Text(examTypeLabel(e.key))),
                    Text('${e.value[0]}/${e.value[1]}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
              const SizedBox(height: 12),
              for (final o in _outcomes.reversed.take(30))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(o.correct ? Icons.check_circle : Icons.cancel,
                      color: o.correct ? Colors.green : theme.colorScheme.error),
                  title: Text('Soru ${o.item.number}: verilen ${o.given ?? '?'}, doğru ${o.item.key}'),
                  subtitle: Text(
                    o.correct ? examTypeLabel(o.type) : '${examTypeLabel(o.type)}${o.learned ? ' · Hata defterine yazıldı' : ''}',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
