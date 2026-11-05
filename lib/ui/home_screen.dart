import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/system_channel.dart';
import '../rag/doc_ingest.dart';
import '../rag/index_store.dart';
import 'ask_screen.dart';
import 'concepts_screen.dart';
import 'reader_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.services});
  final AppServices services;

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
    _learnOld();
  }

  /// Önceki sürümde eklenmiş belgelerden kavram ve tanımları öğrenir.
  Future<void> _learnOld() async {
    try {
      final n = await s.ingestor.learnMissing();
      if (n > 0) _snack('Eski belgelerinden $n kavram ve tanım öğrenildi (Öğrendiklerim).');
    } catch (_) {}
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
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
      _snack('Dosya seçilemedi: $e');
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
    final ready = _docs.where((d) => d.status == 'ready').length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Belgelerim'),
        actions: [
          IconButton(
            tooltip: 'Öğrendiklerim',
            icon: const Icon(Icons.psychology_outlined),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ConceptsScreen(services: s)));
              _refresh();
            },
          ),
          IconButton(
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SettingsScreen(services: s)));
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (s.modelProblem != null)
            MaterialBanner(
              content: Text(s.modelProblem!),
              leading: const Icon(Icons.info_outline),
              actions: [
                TextButton(onPressed: () => setState(() => s.modelProblem = null), child: const Text('Tamam')),
              ],
            ),
          if (s.needsReindex)
            MaterialBanner(
              content: const Text('Yapay zeka anlam araması kuruldu. Eski belgelerin de anlamına göre aranabilmesi '
                  'için bir kez yeniden dizinle (birkaç dakika sürebilir).'),
              leading: const Icon(Icons.auto_awesome),
              actions: [TextButton(onPressed: _reindex, child: const Text('Şimdi dizinle'))],
            ),
          Expanded(
            child: _docs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.menu_book_outlined, size: 56, color: theme.colorScheme.outline),
                          const SizedBox(height: 16),
                          const Text(
                            'Henüz belge yok.\nDers kitabı veya notlarını (PDF, Word, metin) ekle; '
                            'hepsi telefonda kalır, internete gönderilmez.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: _docs.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final d = _docs[i];
                      return ListTile(
                        leading: Icon(_iconFor(d), color: d.status == 'error' ? theme.colorScheme.error : null),
                        title: Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(switch (d.status) {
                          _ when d.path == IndexStore.notesPath => 'Öğrettiğin bilgiler ve düzeltmeler',
                          'ready' => '${d.pages} sayfa · hazır · ${s.index.conceptCount(docId: d.id)} kavram',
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
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(d),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDocument,
        icon: const Icon(Icons.add),
        label: const Text('Belge ekle'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            icon: Icon(s.speechReady ? Icons.forum_outlined : Icons.keyboard),
            label: Text(ready == 0 && !s.aiReady ? 'Soru sor (önce belge ekle)' : 'Asistanla konuş'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => AskScreen(services: s)),
            ),
          ),
        ),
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
