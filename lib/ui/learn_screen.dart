import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../app_services.dart';
import '../rag/answerer.dart';

/// Öğrenme modu: yapay zeka KULLANICIYA soru sorar.
/// Havuzdan (gömülü çıkmış sorular) bir soru seçer, kullanıcı şık işaretler,
/// doğru/yanlış anında gösterilir; "Açıkla" ile buluttan kaynaklı açıklama gelir.
/// Soru modunun (kullanıcı → yapay zeka) tersi; mevcut ekranları hiç değiştirmez.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _Q {
  _Q({required this.course, required this.sinav, required this.answer, required this.stem, required this.options});
  final String course;
  final String sinav;
  final String answer; // 'A'..'E'
  final String stem;
  final Map<String, String> options;
}

class _LearnScreenState extends State<LearnScreen> {
  AppServices get s => widget.services;
  final _rng = Random();

  List<_Q> _all = const [];
  List<String> _courses = const [];
  String? _course; // null = tüm dersler
  bool _loaded = false;

  _Q? _current;
  String? _selected; // seçilen şık
  bool _result = false; // sonuç gösterildi mi
  bool _explaining = false;
  String? _explanation;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = <_Q>[];
    try {
      final raw = await rootBundle.loadString('assets/quiz/sorular.jsonl');
      for (final line in raw.split('\n')) {
        if (line.trim().isEmpty) continue;
        try {
          list.add(_parse(jsonDecode(line) as Map<String, dynamic>));
        } catch (_) {}
      }
    } catch (_) {}
    _all = list.where((q) => q.options.length >= 2 && q.options.containsKey(q.answer)).toList();
    _courses = ({for (final q in _all) q.course}.toList())..sort();
    if (!mounted) return;
    setState(() => _loaded = true);
    _next();
  }

  static final _optRe = RegExp(r'^\s*([A-E])\)\s*(.*)$');

  _Q _parse(Map<String, dynamic> r) {
    final text = (r['text'] ?? '').toString();
    final stemLines = <String>[];
    final options = <String, String>{};
    String? cur;
    for (final ln in text.split('\n')) {
      final m = _optRe.firstMatch(ln);
      if (m != null) {
        cur = m.group(1);
        options[cur!] = m.group(2)!.trim();
      } else if (cur != null) {
        options[cur] = '${options[cur]} ${ln.trim()}'.trim();
      } else {
        stemLines.add(ln.trim());
      }
    }
    var stem = stemLines.join(' ').trim().replaceFirst(RegExp(r'^\d+\.\s*'), '');
    return _Q(
      course: (r['course'] ?? '').toString(),
      sinav: (r['sinav'] ?? '').toString(),
      answer: (r['answer'] ?? '').toString(),
      stem: stem,
      options: options,
    );
  }

  void _next() {
    final pool = _course == null ? _all : _all.where((q) => q.course == _course).toList();
    if (pool.isEmpty) {
      setState(() => _current = null);
      return;
    }
    setState(() {
      _current = pool[_rng.nextInt(pool.length)];
      _selected = null;
      _result = false;
      _explaining = false;
      _explanation = null;
    });
    _speakQuestion();
  }

  void _speakQuestion() {
    final q = _current;
    if (q == null) return;
    // Sesli mod ve otomatik okuma açıksa soruyu sesli oku (model paketi varsa).
    final mode = s.settings.interactionMode;
    final speak = mode == 'sesli' || (mode == 'hibrit' && s.settings.autoSpeak);
    if (!speak) return;
    final buf = StringBuffer(q.stem);
    for (final l in const ['A', 'B', 'C', 'D', 'E']) {
      if (q.options.containsKey(l)) buf.write('. $l şıkkı: ${q.options[l]}');
    }
    s.tts?.speak(buf.toString());
  }

  void _choose(String letter) {
    if (_result) return;
    setState(() {
      _selected = letter;
      _result = true;
    });
    final q = _current;
    if (q != null && s.tts != null && (s.settings.interactionMode != 'goruntulu')) {
      s.tts!.speak(letter == q.answer ? 'Doğru.' : 'Yanlış. Doğru cevap ${q.answer} şıkkı.');
    }
    // Ayarda "otomatik açıkla" açıksa, butona basmadan açıklamayı getir.
    if (s.settings.autoExplain) {
      _explain();
    }
  }

  Future<void> _explain() async {
    final q = _current;
    if (q == null) return;
    if (!s.cloudReady) {
      setState(() => _explanation = 'Açıklama için internet (bulut) gerekiyor. Ayarlar > Bağlantı bölümünden açabilirsin.');
      return;
    }
    setState(() {
      _explaining = true;
      _explanation = null;
    });
    final opts = const ['A', 'B', 'C', 'D', 'E']
        .where((l) => q.options.containsKey(l))
        .map((l) => '$l) ${q.options[l]}')
        .join('\n');
    final prompt = 'Soru: ${q.stem}\n$opts\n\n'
        'Bu sorunun doğru cevabı ${q.answer} şıkkıdır. Doğru cevabın neden doğru olduğunu '
        've gerekiyorsa diğer şıkların neden yanlış olduğunu kaynaklara dayanarak kısaca açıkla.';
    try {
      final a = await s.cloudAnswerer.answer(prompt);
      if (!mounted) return;
      setState(() {
        _explanation = a.displayText.isEmpty ? '(açıklama gelmedi)' : a.displayText;
        _explaining = false;
      });
      if (s.settings.autoSpeak || s.settings.interactionMode == 'sesli') {
        s.tts?.speak(_explanation!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _explanation = 'Açıklama alınamadı (internet/sunucu). Birazdan tekrar dene.';
        _explaining = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Öğrenme modu'),
        actions: [
          if (s.tts != null)
            IconButton(
              tooltip: 'Soruyu sesli oku',
              icon: const Icon(Icons.volume_up_outlined),
              onPressed: _current == null ? null : _speakForce,
            ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const Icon(Icons.psychology_alt_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Yapay zeka sana soru soruyor. Şıkkı seç; doğru/yanlış hemen görünür, '
                          '"Açıkla" ile nedenini öğren.', style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButton<String?>(
                  isExpanded: true,
                  value: _course,
                  hint: const Text('Tüm dersler'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Tüm dersler')),
                    for (final c in _courses) DropdownMenuItem<String?>(value: c, child: Text(c, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (c) {
                    setState(() => _course = c);
                    _next();
                  },
                ),
                const SizedBox(height: 8),
                if (_current == null)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Bu derste soru bulunamadı.')),
                  )
                else ...[
                  _QuestionCard(q: _current!, selected: _selected, result: _result, onChoose: _choose),
                  const SizedBox(height: 12),
                  if (_result) ...[
                    _ResultBanner(correct: _selected == _current!.answer, answer: _current!.answer),
                    const SizedBox(height: 12),
                    if (_explanation == null)
                      FilledButton.tonalIcon(
                        onPressed: _explaining ? null : _explain,
                        icon: _explaining
                            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.menu_book_outlined),
                        label: Text(_explaining ? 'Kaynaktan açıklanıyor…' : 'Açıkla (kaynaklı)'),
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Açıklama', style: theme.textTheme.titleSmall),
                              const SizedBox(height: 6),
                              SelectableText(_explanation!),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _next,
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Sonraki soru'),
                    ),
                  ],
                ],
              ],
            ),
    );
  }

  void _speakForce() {
    final q = _current;
    if (q == null) return;
    final buf = StringBuffer(q.stem);
    for (final l in const ['A', 'B', 'C', 'D', 'E']) {
      if (q.options.containsKey(l)) buf.write('. $l şıkkı: ${q.options[l]}');
    }
    s.tts?.speak(buf.toString());
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.q, required this.selected, required this.result, required this.onChoose});
  final _Q q;
  final String? selected;
  final bool result;
  final void Function(String letter) onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final letters = const ['A', 'B', 'C', 'D', 'E'].where((l) => q.options.containsKey(l)).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 8, children: [
              Chip(label: Text(q.course, overflow: TextOverflow.ellipsis), visualDensity: VisualDensity.compact),
              if (q.sinav.isNotEmpty)
                Chip(label: Text(q.sinav == 'ara' ? 'Ara sınav' : 'Final'), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 8),
            Text(q.stem, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            for (final l in letters)
              _OptionTile(
                letter: l,
                text: q.options[l] ?? '',
                state: !result
                    ? _OptState.normal
                    : l == q.answer
                        ? _OptState.correct
                        : (l == selected ? _OptState.wrong : _OptState.normal),
                onTap: result ? null : () => onChoose(l),
              ),
          ],
        ),
      ),
    );
  }
}

enum _OptState { normal, correct, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.letter, required this.text, required this.state, this.onTap});
  final String letter;
  final String text;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (border, bg, icon, color) = switch (state) {
      _OptState.correct => (theme.colorScheme.primary, theme.colorScheme.primaryContainer, Icons.check_circle, Colors.green.shade700),
      _OptState.wrong => (theme.colorScheme.error, theme.colorScheme.errorContainer, Icons.cancel, theme.colorScheme.error),
      _OptState.normal => (theme.colorScheme.outlineVariant, null, null, null),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: border, width: state == _OptState.normal ? 1 : 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(radius: 14, child: Text(letter, style: const TextStyle(fontSize: 13))),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
              if (icon != null) ...[const SizedBox(width: 6), Icon(icon, color: color, size: 22)],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.correct, required this.answer});
  final bool correct;
  final String answer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: correct ? theme.colorScheme.primaryContainer : theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(correct ? Icons.check_circle : Icons.cancel,
              color: correct ? Colors.green.shade700 : theme.colorScheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              correct ? 'Doğru! 🎉' : 'Yanlış. Doğru cevap: $answer şıkkı.',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}
