import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/user_data.dart';
import 'widgets.dart';

/// Daha önce sorulan sorular ve cevapları; aranabilir. Bir soruya dokununca
/// ayrıntısı açılır, "Yeniden sor" ile soru ekranına gönderilir.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  List<HistoryEntry> _items = const [];

  @override
  void initState() {
    super.initState();
    _items = widget.services.userData.history();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() => setState(() => _items = widget.services.userData.history(query: _search.text));

  String _when(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  Future<void> _open(HistoryEntry e) async {
    final again = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(_when(e.time)),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(e.question),
            const SizedBox(height: 12),
            Text(e.answer, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (e.source.isNotEmpty) ...[const SizedBox(height: 6), Text('Kaynak: ${e.source}')],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Kapat')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yeniden sor')),
        ],
      ),
    );
    if (again == true && mounted) Navigator.pop(context, e.question);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Geçmiş'),
        actions: [
          IconButton(
            tooltip: 'Geçmişi temizle',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _items.isEmpty
                ? null
                : () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Geçmiş silinsin mi?'),
                        content: const Text('Sorulan soruların listesi silinir. Bilgi bankası ve Hata defteri etkilenmez.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      widget.services.userData.clearHistory();
                      _load();
                    }
                  },
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Soru ya da cevapta ara'),
            onChanged: (_) => _load(),
          ),
        ),
        Expanded(
          child: _items.isEmpty
              ? const EmptyState(
                  icon: Icons.history,
                  title: 'Geçmiş boş',
                  message: 'Sorduğun sorular ve cevapları burada listelenir.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final e = _items[i];
                    return Card(
                      child: ListTile(
                        title: Text(e.question, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${e.answer}\n${_when(e.time)}${e.source.isEmpty ? '' : ' · ${e.source}'}',
                            maxLines: 3, overflow: TextOverflow.ellipsis),
                        isThreeLine: true,
                        onTap: () => _open(e),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
