import 'package:flutter/material.dart';

import '../app_services.dart';
import '../rag/index_store.dart';

/// Belgeyi sayfa sayfa gösterir ve istenen yerden sesli okur.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.services, required this.document});
  final AppServices services;
  final DocumentRow document;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final List<({int page, String heading, String text})> _parts = _buildParts();
  int? _readingFrom;

  AppServices get s => widget.services;

  /// Parçalar arasındaki örtüşmeyi (aynı sayfada tekrar eden kelimeler)
  /// çıkarır; böylece sesli okumada cümleler iki kez okunmaz.
  List<({int page, String heading, String text})> _buildParts() {
    final chunks = s.index.chunksOfDocument(widget.document.id);
    final out = <({int page, String heading, String text})>[];
    List<String>? prevWords;
    int? prevPage;
    for (final c in chunks) {
      var words = c.text.split(' ');
      if (prevWords != null && prevPage == c.page) {
        final overlap = _overlap(prevWords, words);
        if (overlap > 0) words = words.sublist(overlap);
      }
      if (words.isNotEmpty) out.add((page: c.page, heading: c.heading, text: words.join(' ')));
      prevWords = c.text.split(' ');
      prevPage = c.page;
    }
    return out;
  }

  static int _overlap(List<String> a, List<String> b) {
    final max = a.length < b.length ? a.length : b.length;
    for (var n = max > 80 ? 80 : max; n >= 8; n--) {
      var same = true;
      for (var i = 0; i < n; i++) {
        if (a[a.length - n + i] != b[i]) {
          same = false;
          break;
        }
      }
      if (same) return n;
    }
    return 0;
  }

  @override
  void dispose() {
    s.stopSpeaking();
    super.dispose();
  }

  Future<void> _readFrom(int index) async {
    final tts = s.tts;
    if (tts == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sesli okuma için model paketi gerekli (Ayarlar > Model paketi).')),
      );
      return;
    }
    await tts.stop();
    setState(() => _readingFrom = index);
    // Kuyruğa birkaç parça birden eklenir; okundukça bir sonraki hazırlanır.
    for (var i = index; i < _parts.length && i < index + 40; i++) {
      final p = _parts[i];
      tts.enqueue(p.heading.isNotEmpty && (i == index || _parts[i - 1].heading != p.heading)
          ? '${p.heading}. ${p.text}'
          : p.text);
    }
    await tts.whenIdle();
    if (mounted) setState(() => _readingFrom = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.document.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (_readingFrom != null)
            IconButton(
              tooltip: 'Durdur',
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: () async {
                await s.stopSpeaking();
                if (mounted) setState(() => _readingFrom = null);
              },
            )
          else
            IconButton(
              tooltip: 'Baştan sesli oku',
              icon: const Icon(Icons.play_circle_outline),
              onPressed: _parts.isEmpty ? null : () => _readFrom(0),
            ),
        ],
      ),
      body: _parts.isEmpty
          ? const Center(child: Text('Bu belgede gösterilecek metin yok.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _parts.length,
              itemBuilder: (_, i) {
                final p = _parts[i];
                final newPage = i == 0 || _parts[i - 1].page != p.page;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (newPage)
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 4),
                        child: Text('Sayfa ${p.page}', style: theme.textTheme.labelLarge),
                      ),
                    InkWell(
                      onTap: () => _readFrom(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          p.text,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            backgroundColor: _readingFrom == i ? theme.colorScheme.secondaryContainer : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
      bottomNavigationBar: const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text('Bir paragrafa dokun: oradan itibaren sesli okunur.', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
