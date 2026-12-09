import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/system_channel.dart';
import '../sinav/exam_sources.dart';

/// Sınav > Kaynaklar: soruların cevaplanırken bakılacağı kitaplar ve notlar (Windows'taki "Kaynaklar"
/// bölümünün karşılığı). Dosyalar Gemini'nin dosya deposuna yüklenir; aynı Gemini anahtarıyla Windows
/// programından yüklenenler de burada görünür.
class SourcesScreen extends StatefulWidget {
  const SourcesScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<SourcesScreen> createState() => _SourcesScreenState();
}

class _SourcesScreenState extends State<SourcesScreen> {
  AppServices get s => widget.services;
  ExamSources get src => s.sources;

  @override
  void initState() {
    super.initState();
    src.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => src.refresh());
  }

  @override
  void dispose() {
    src.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _add(int section) async {
    ({String path, String name, String ext})? picked;
    try {
      picked = await SystemChannel.pickDocument();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Dosya seçilemedi: $e')));
      return;
    }
    if (picked == null) return;
    final ok = await src.add(picked.path, picked.name, section);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Yüklendi: ${picked.name}')));
    }
  }

  Future<void> _remove(SourceDoc doc, int section) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kaynak silinsin mi?'),
        content: Text('${doc.title} depodan silinir (Windows programında da kullanılamaz olur).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (sure == true) await src.remove(doc, section);
  }

  Widget _group(int section) {
    final theme = Theme.of(context);
    final docs = src.docs[section] ?? const <SourceDoc>[];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(section == 0 ? 'Ortak kaynaklar (bütün bölümler)' : '$section. Bölüm kaynakları', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            if (docs.isEmpty)
              Text('Bu depoda kaynak yok.', style: theme.textTheme.bodySmall)
            else
              for (final d in docs)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(d.state == 'STATE_ACTIVE'
                      ? Icons.check_circle_outline
                      : (d.state == 'STATE_FAILED' ? Icons.error_outline : Icons.hourglass_empty)),
                  title: Text(d.title),
                  subtitle: Text([d.stateText, sourceSizeText(d.bytes)].where((t) => t.isNotEmpty).join(' · ')),
                  trailing: IconButton(
                    tooltip: 'Sil',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: src.busy ? null : () => _remove(d, section),
                  ),
                ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: src.busy ? null : () => _add(section),
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Dosya ekle'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final section = s.settings.examSourceSection;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kaynaklar'),
        actions: [
          IconButton(tooltip: 'Yenile', onPressed: src.busy ? null : src.refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'Kitaplarınızı ve notlarınızı (PDF, .docx, .txt, .md; dosya başına en çok 100 MB) buraya yükleyin. '
            '“Soruları verilen kaynaklara göre cevapla” açıkken Gemini soruları bu kaynaklara bakarak cevaplar. '
            'Kaynaklar Gemini anahtarınıza bağlı depoda durur: aynı anahtarla Windows programından yüklenenler de '
            'burada görünür ve kullanılır.',
            style: theme.textTheme.bodySmall,
          ),
          if (!s.settings.examUseSources)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Seçenek şu an kapalı: program kaynaksız çalışıyor (Ayarlar > Sınav).',
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (src.busy)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Expanded(child: Text(src.progress.isEmpty ? 'Çalışıyor…' : src.progress)),
              ]),
            ),
          if (src.problem.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(src.problem, style: TextStyle(color: theme.colorScheme.error)),
            ),
          const SizedBox(height: 8),
          _group(0),
          if (section > 0) _group(section),
        ],
      ),
    );
  }
}
