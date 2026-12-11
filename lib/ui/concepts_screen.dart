import 'package:flutter/material.dart';

import '../app_services.dart';
import '../rag/index_store.dart';
import 'main_shell.dart';
import 'mistakes_screen.dart';
import 'widgets.dart';
import 'shell_nav.dart';

/// "Bilgi Bankası": kitaplardan çıkarılan kavram ve tanımlar ile kullanıcının
/// öğrettiği bilgiler. Buradan yeni bilgi öğretilebilir, yanlış öğrenilen
/// kavram silinebilir.
class ConceptsScreen extends StatefulWidget {
  const ConceptsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<ConceptsScreen> createState() => _ConceptsScreenState();
}

class _ConceptsScreenState extends State<ConceptsScreen> {
  final _search = TextEditingController();
  List<ConceptRow> _items = const [];
  int _total = 0;

  AppServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    MainShell.active.addListener(_onTab);
    _load();
  }

  void _onTab() {
    if (MainShell.active.value == 'kavram' && mounted) _load();
  }

  @override
  void dispose() {
    MainShell.active.removeListener(_onTab);
    _search.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _total = s.index.conceptCount();
      _items = s.index.listConcepts(query: _search.text, limit: 400);
    });
  }

  Future<void> _teach() async {
    final term = TextEditingController();
    final info = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bilgi öğret'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Öğrettiğin bilgi soruları cevaplarken ve çözerken kitaplardan önce kullanılır.'),
              const SizedBox(height: 12),
              TextField(
                controller: term,
                decoration: const InputDecoration(
                  labelText: 'Kavram (isteğe bağlı)',
                  hintText: 'ör. Fotosentez',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: info,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Bilgi / tanım',
                  hintText: 'ör. Yeşil bitkilerin ışık enerjisiyle besin üretmesidir.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Öğret')),
        ],
      ),
    );
    final t = term.text.trim();
    final i = info.text.trim();
    term.dispose();
    info.dispose();
    if (ok != true || i.length < 5) return;
    try {
      final def = t.isEmpty || i.toLowerCase().startsWith(t.toLowerCase()) ? i : '$t: $i';
      await s.ingestor.teach(
        text: def,
        heading: t.isEmpty ? 'Öğretilen bilgi' : t,
        term: t.isEmpty ? null : t,
        definition: t.isEmpty ? null : i,
      );
      _load();
      _snack('Öğrendim. Bu bilgiyi bundan sonra kullanacağım.');
    } catch (e) {
      _snack('Kaydedilemedi: ${friendlyError(e)}');
    }
  }

  Future<void> _open(ConceptRow c) async {
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.term, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(_origin(c), style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              SelectableText(c.definition, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              Wrap(spacing: 8, children: [
                if (s.tts != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.volume_up_outlined),
                    label: const Text('Sesli oku'),
                    onPressed: () => s.tts?.speak(c.definition),
                  ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Yanlış öğrenilmiş, sil'),
                  onPressed: () {
                    s.index.deleteConcept(c.id);
                    Navigator.pop(ctx);
                    _load();
                  },
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  static String _origin(ConceptRow c) => switch (c.kind) {
        'ogretilen' => 'Senin öğrettiğin',
        'sozluk' => '${c.docTitle} · sayfa ${c.page} · sözlük',
        _ => '${c.docTitle} · sayfa ${c.page}',
      };

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: ShellNav.leadingOf(context),
        title: const Text('Bilgi Bankası'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => MistakesScreen(services: s)))
                .then((_) => _load()),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Hata defteri'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // sekmeler aynı sayfada: yüzen düğmeler uçuş canlandırması paylaşmasın
        onPressed: _teach,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Bilgi öğret'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Kavram veya tanımda ara…',
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          _load();
                        },
                      ),
              ),
              onChanged: (_) => _load(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _total == 0
                    ? 'Henüz öğrenilmiş kavram yok.'
                    : 'Kitaplarından ve senden öğrenilen $_total kavram/tanım. Sorular çözülürken bunlar kullanılır.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
          Expanded(
            child: _items.isEmpty
                ? EmptyState(
                    icon: Icons.psychology_outlined,
                    title: _total == 0 ? 'Bilgi bankası boş' : 'Sonuç yok',
                    message: _total == 0
                        ? 'Kitap eklediğinde içindeki tanımlar ("… denir", "… nedir?", "Kavram: tanım" gibi) '
                            'kendiliğinden öğrenilir. "Bilgi öğret" ile kendin de ekleyebilirsin.'
                        : 'Aramaya uyan kavram yok.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final c = _items[i];
                      return Card(
                        child: ListTile(
                          leading: IconBadge(icon: c.kind == 'ogretilen' ? Icons.school : Icons.menu_book_outlined),
                          title: Text(c.term, style: Theme.of(context).textTheme.titleMedium),
                          subtitle: Text(
                            '${c.definition}\n${_origin(c)}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          onTap: () => _open(c),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
