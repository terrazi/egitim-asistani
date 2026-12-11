import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/system_channel.dart';
import '../rag/doc_ingest.dart';
import '../rag/index_store.dart';
import 'main_shell.dart';
import 'reader_screen.dart';
import 'widgets.dart';
import 'shell_nav.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.services, this.onOpenAssistant});
  final AppServices services;

  /// Alt menüde Asistan bölümüne geçer.
  final VoidCallback? onOpenAssistant;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late List<DocumentRow> _docs = widget.services.index.listDocuments();
  Timer? _releaseTimer;
  bool _picking = false;

  AppServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MainShell.active.addListener(_onTab);
    _learnOld();
  }

  void _onTab() {
    if (MainShell.active.value == 'kitaplar' && mounted) _refresh();
  }

  /// Önceki sürümde eklenmiş belgelerden kavram ve tanımları öğrenir.
  Future<void> _learnOld() async {
    unawaited(s.indexInBackground());
    try {
      final n = await s.ingestor.learnMissing();
      if (n > 0) _snack('Eski belgelerinden $n kavram ve tanım öğrenildi (Bilgi Bankası).');
    } catch (_) {}
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    MainShell.active.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Kısa geçişlerde (dosya seçici vb.) modeller bellekte kalsın;
      // 45 sn'den uzun arka planda kalırsa bırakılsın (telefon rahatlasın).
      _releaseTimer?.cancel();
      _releaseTimer = Timer(const Duration(seconds: 45), s.releaseModels);
      // Arka plandayken kapatılırsak bu, bellek yetmezliği sayılmasın.
      s.loadGuard.clearMarkers(AppServices.guardedModels);
    } else if (state == AppLifecycleState.resumed) {
      _releaseTimer?.cancel();
    }
  }

  void _refresh() => setState(() => _docs = s.index.listDocuments());

  Future<void> _addDocument() async {
    if (_picking) return;
    _picking = true;
    ({String path, String name, String ext})? picked;
    try {
      picked = await SystemChannel.pickDocument();
    } catch (e) {
      _snack('Dosya seçilemedi: ${friendlyError(e)}');
    } finally {
      _picking = false;
    }
    if (picked == null || !mounted) return;
    const supported = {'pdf', 'docx', 'txt'};
    if (!supported.contains(picked.ext)) {
      _snack('Bu dosya türü desteklenmiyor. PDF, Word (.docx) veya metin (.txt) seç.');
      return;
    }
    final title = picked.name.replaceAll(RegExp(r'\.(pdf|docx|txt)$', caseSensitive: false), '');
    final source = picked.path;
    final before = s.index.conceptCount();
    await _runWithDialog('Belge işleniyor', s.ingestor.ingest(source, title, ext: picked.ext));
    unawaited(s.indexInBackground());
    final learned = s.index.conceptCount() - before;
    if (learned > 0) _snack('Bu belgeden $learned kavram ve tanım öğrenildi. Sorular çözülürken kullanılacak.');
    try {
      final tmp = File(source);
      if (await tmp.exists()) await tmp.delete();
    } catch (_) {}
    _refresh();
  }

  Future<void> _reindex() async {
    await _runWithDialog('Anlam araması için yeniden dizinleniyor', s.ingestor.reembedAll());
    if (mounted) setState(() {});
  }

  Future<void> _runWithDialog(String title, Stream<IngestProgress> stream) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ProgressDialog(title: title, stream: stream),
      );

  Future<void> _delete(DocumentRow d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Belge silinsin mi?'),
        content: Text('"${d.title}" ve arama dizini telefondan silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    s.index.deleteDocument(d.id);
    try {
      final f = File(d.path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    _refresh();
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  IconData _iconFor(DocumentRow d) {
    if (d.status == 'error') return Icons.error_outline;
    if (d.path == IndexStore.notesPath) return Icons.school_outlined;
    if (d.path.endsWith('.docx')) return Icons.description_outlined;
    if (d.path.endsWith('.txt')) return Icons.notes_outlined;
    return Icons.picture_as_pdf_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final books = _docs.where((d) => d.path != IndexStore.notesPath).toList();
    final ready = books.where((d) => d.status == 'ready').length;
    final concepts = s.index.conceptCount();
    return Scaffold(
      appBar: AppBar(leading: ShellNav.leadingOf(context), title: const Text('Kitaplarım')),
      body: Column(
        children: [
          if (s.modelProblem != null)
            InfoStrip(
              icon: Icons.info_outline,
              text: s.modelProblem!,
              onClose: () => setState(() => s.modelProblem = null),
            ),
          ValueListenableBuilder<double?>(
            valueListenable: s.backgroundIndexing,
            builder: (context, p, _) => p == null
                ? const SizedBox.shrink()
                : InfoStrip(
                    icon: Icons.auto_awesome,
                    text: 'Kitapların anlamına göre dizinleniyor (%${(p * 100).round()}). '
                        'Bu sırada soru sorabilirsin; bitince cevaplar daha isabetli olur.',
                    action: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(value: p),
                    ),
                  ),
          ),
          if (s.needsReindex)
            InfoStrip(
              icon: Icons.auto_awesome,
              text: 'Yapay zeka anlam araması kuruldu. Eski kitapların da anlamına göre aranabilmesi için '
                  'bir kez yeniden dizinle (birkaç dakika sürebilir).',
              action: TextButton(onPressed: _reindex, child: const Text('Şimdi dizinle')),
            ),
          Expanded(
            child: _docs.isEmpty
                ? EmptyState(
                    icon: Icons.library_books_outlined,
                    title: 'Henüz kitap yok',
                    message: 'Ders kitabı veya notlarını (PDF, Word, metin) ekle. Asistan onları okur, içindeki '
                        'tanım ve kavramları öğrenir; soruları bunlara göre cevaplar. Her şey telefonda kalır.',
                    action: FilledButton.icon(
                      onPressed: _addDocument,
                      icon: const Icon(Icons.add),
                      label: const Text('Kitap ekle'),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            _Stat(value: '$ready', label: 'kitap'),
                            _Stat(value: '$concepts', label: 'öğrenilen kavram'),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonalIcon(
                                  onPressed: widget.onOpenAssistant,
                                  icon: const Icon(Icons.forum_outlined),
                                  label: const Text('Soru sor'),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final d in _docs) ...[
                        Card(child: _docTile(theme, d)),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: _docs.isEmpty
          ? null
          : FloatingActionButton.extended(
              heroTag: null, // sekmeler aynı sayfada: yüzen düğmeler uçuş canlandırması paylaşmasın
              onPressed: _addDocument,
              icon: const Icon(Icons.add),
              label: const Text('Kitap ekle'),
            ),
    );
  }

  Widget _docTile(ThemeData theme, DocumentRow d) {
    final notes = d.path == IndexStore.notesPath;
    return ListTile(
      leading: IconBadge(icon: _iconFor(d)),
      title: Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
      subtitle: Text(switch (d.status) {
        _ when notes => 'Öğrettiğin bilgiler ve düzeltmeler',
        'ready' => '${d.pages} sayfa · ${s.index.conceptCount(docId: d.id)} kavram öğrenildi',
        'error' => 'Okunamadı — silip tekrar dene',
        _ => 'Yarım kaldı — silip tekrar ekle',
      }),
      onTap: d.status == 'ready'
          ? () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => ReaderScreen(services: s, document: d)),
              )
          : null,
      trailing: IconButton(
        tooltip: 'Sil',
        icon: Icon(Icons.delete_outline, color: theme.colorScheme.onSurfaceVariant),
        onPressed: () => _delete(d),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.primary)),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ProgressDialog extends StatelessWidget {
  const _ProgressDialog({required this.title, required this.stream});
  final String title;
  final Stream<IngestProgress> stream;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: StreamBuilder<IngestProgress>(
        stream: stream,
        builder: (context, snap) {
          final p = snap.data;
          final done = snap.connectionState == ConnectionState.done;
          final error = p?.error;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(value: done ? 1.0 : p?.fraction),
              const SizedBox(height: 12),
              Text(
                error ?? p?.stage ?? 'Başlıyor…',
                style: error == null ? null : TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              if (done) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
