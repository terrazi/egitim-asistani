import 'package:flutter/material.dart';

import '../app_services.dart';
import '../rag/exam_methods.dart';
import '../rag/mistakes.dart';
import 'practice_screen.dart';
import 'widgets.dart';

/// Hata defteri: "Yanlış, düzelt" ile düzeltilen sorular, türüne göre.
/// Asistan aynı türden yeni sorularda en benzer düzeltmeyi ders olarak
/// kullanır; buradan gözden geçirilebilir ya da silinebilir.
class MistakesScreen extends StatefulWidget {
  const MistakesScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<MistakesScreen> createState() => _MistakesScreenState();
}

class _MistakesScreenState extends State<MistakesScreen> {
  List<Mistake> _items = const [];
  ExamType? _filter;
  bool _filtered = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _items = listMistakes(widget.services.index));

  Future<void> _delete(Mistake m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: const Text('Asistan bu düzeltmeyi artık kullanmaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    widget.services.index.deleteChunk(m.chunkId);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = <ExamType?, int>{};
    for (final m in _items) {
      counts[m.type] = (counts[m.type] ?? 0) + 1;
    }
    final kinds = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final shown = _filtered ? _items.where((m) => m.type == _filter).toList() : _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hata defteri'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => PracticeScreen(services: widget.services)))
                .then((_) => _load()),
            icon: const Icon(Icons.school_outlined),
            label: const Text('Alıştırma'),
          ),
        ],
      ),
      body: _items.isEmpty
          ? const EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'Hata defteri boş',
              message: 'Bir cevap yanlışsa cevabın altındaki "Yanlış, düzelt" ile doğru şıkkı seç. Asistan doğru '
                  'cevabın nedenini çıkarır ve buraya yazar; aynı türden sorularda bu hatayı tekrarlamamak için kullanır.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text('${_items.length} düzeltme. Asistan, aynı türden yeni bir soruda en benzer düzeltmeyi ders olarak kullanır.',
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ChoiceChip(
                    label: Text('Tümü (${_items.length})'),
                    selected: !_filtered,
                    onSelected: (_) => setState(() => _filtered = false),
                  ),
                  for (final k in kinds)
                    ChoiceChip(
                      label: Text('${examTypeLabel(k)} (${counts[k]})'),
                      selected: _filtered && _filter == k,
                      onSelected: (_) => setState(() {
                        _filtered = true;
                        _filter = k;
                      }),
                    ),
                ]),
                const SizedBox(height: 12),
                for (final m in shown)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text(examTypeLabel(m.type),
                                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
                            ),
                            IconButton(
                              tooltip: 'Sil',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(m),
                            ),
                          ]),
                          Text(m.question, maxLines: 6, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 8),
                          Text.rich(TextSpan(children: [
                            if (m.wrong != null) ...[
                              TextSpan(text: 'Verilen: ${m.wrong}', style: TextStyle(color: theme.colorScheme.error)),
                              const TextSpan(text: '   '),
                            ],
                            TextSpan(
                              text: 'Doğrusu: ${m.correct}) ${m.correctText}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ])),
                          if (m.explanation.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(m.explanation, style: theme.textTheme.bodyMedium),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
