import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../app_services.dart';
import '../core/system_channel.dart';
import '../rag/library.dart';
import 'widgets.dart';

/// Ayarlar > Kütüphaneler: kurulu hazır kütüphaneler (aç/kapat, kaldır) ve
/// kütüphane paketi kurma.
class LibrarySection extends StatefulWidget {
  const LibrarySection({super.key, required this.services});
  final AppServices services;

  @override
  State<LibrarySection> createState() => _LibrarySectionState();
}

class _LibrarySectionState extends State<LibrarySection> {
  AppServices get s => widget.services;
  List<List<PickedFile>> _copied = const [];

  @override
  void initState() {
    super.initState();
    _findCopied();
  }

  Future<void> _findCopied() async {
    if (!Platform.isIOS) return;
    final groups = await findCopiedLibraryParts();
    if (mounted) setState(() => _copied = groups);
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pick() async {
    List<PickedFile>? parts;
    try {
      parts = await SystemChannel.pickModelPack();
    } catch (e) {
      _snack('Dosya seçici açılamadı: ${friendlyError(e)}');
      return;
    }
    if (parts == null || parts.isEmpty || !mounted) return;
    await _import([parts]);
  }

  Future<void> _import(List<List<PickedFile>> groups) async {
    final messages = <String>[];
    for (final parts in groups) {
      if (!mounted) return;
      final msg = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ImportDialog(services: s, parts: parts),
      );
      if (msg != null) messages.add(msg);
    }
    try {
      await SystemChannel.releasePack();
    } catch (_) {}
    await _findCopied();
    if (!mounted) return;
    setState(() {});
    if (messages.isNotEmpty) _snack(messages.join(' '));
  }

  Future<void> _remove(Library l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${l.name} kaldırılsın mı?'),
        content: Text('Telefonda ${_size(l.bytes)} yer açılır. Gerekirse paketi yeniden kurabilirsin.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaldır')),
        ],
      ),
    );
    if (ok != true) return;
    await s.removeLibrary(l);
    if (mounted) setState(() {});
  }

  static String _size(int bytes) =>
      bytes >= 1 << 30 ? '${(bytes / (1 << 30)).toStringAsFixed(1)} GB' : '${(bytes / (1 << 20)).round()} MB';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (s.libraries.isEmpty)
        const Text('Henüz kütüphane kurulu değil. Kütüphane paketi kurulunca kitaplarında bulunmayan '
            'bilgiler buradan, kaynağıyla birlikte cevaplanır.')
      else
        for (final l in s.libraries)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: s.libraryEnabled(l),
            onChanged: (v) async {
              await s.settings.setLibraryEnabled(l.id, v);
              if (mounted) setState(() {});
            },
            title: Text(l.name),
            subtitle: Text([
              if (l.description.isNotEmpty) l.description,
              [
                if (l.documents > 0) '${l.documents} ${l.id == 'vikipedi' ? 'madde' : 'kitap'}',
                if (l.bytes > 0) _size(l.bytes),
                if (l.date.isNotEmpty) l.date,
              ].join(' · '),
              if (l.license.isNotEmpty) l.license,
            ].join('\n')),
            secondary: IconButton(
              tooltip: 'Kaldır',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _remove(l),
            ),
          ),
      const SizedBox(height: 4),
      Text('Arama sırası: önce kendi kitapların, sonra açık kütüphaneler yukarıdaki sırayla.',
          style: theme.textTheme.bodySmall),
      const SizedBox(height: 12),
      if (_copied.isNotEmpty) ...[
        FilledButton.icon(
          icon: const Icon(Icons.download_done),
          label: const Text('Kopyaladığın kütüphane paketlerini kur'),
          onPressed: () => _import(_copied),
        ),
        const SizedBox(height: 4),
        Text(_copied.map((g) => g.first.name.replaceAll(RegExp(r'\.\d{3}$'), '')).join(', '),
            style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
      ],
      OutlinedButton.icon(
        icon: const Icon(Icons.library_add_outlined),
        label: const Text('Kütüphane paketi kur'),
        onPressed: _pick,
      ),
    ]);
  }
}

/// iPhone: uygulamanın klasörüne kopyalanmış kütüphane paketleri (her paket
/// ayrı grup; parçalar sıralı).
Future<List<List<PickedFile>>> findCopiedLibraryParts() async {
  final groups = <String, List<PickedFile>>{};
  try {
    final docs = await getApplicationDocumentsDirectory();
    final re = RegExp(r'^(.*kutuphane.*\.tar)(\.\d{3})?$', caseSensitive: false);
    await for (final e in docs.list()) {
      if (e is! File) continue;
      final name = e.uri.pathSegments.last;
      final m = re.firstMatch(name);
      if (m == null) continue;
      groups
          .putIfAbsent(m.group(1)!.toLowerCase(), () => [])
          .add(PickedFile(uri: Uri.file(e.path).toString(), name: name, size: await e.length()));
    }
  } catch (_) {}
  final keys = groups.keys.toList()..sort();
  return [for (final k in keys) groups[k]!..sort((a, b) => a.name.compareTo(b.name))];
}

class _ImportDialog extends StatefulWidget {
  const _ImportDialog({required this.services, required this.parts});
  final AppServices services;
  final List<PickedFile> parts;

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  double? _progress;
  String? _error;
  String? _done;
  StreamSubscription<({int done, int total})>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = SystemChannel.packProgress.listen((p) {
      if (!mounted || p.total <= 0) return;
      setState(() => _progress = (p.done / p.total).clamp(0, 1));
    });
    _run();
  }

  Future<void> _run() async {
    try {
      final msg = await widget.services.importLibraryPack(widget.parts);
      if (mounted) setState(() => _done = msg);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  /// Kurulumdan sonra paket dosyaları gereksizdir; istenirse silinir.
  Future<void> _deleteAndClose() async {
    try {
      await SystemChannel.deleteDocuments([for (final p in widget.parts) p.uri]);
    } catch (_) {}
    if (mounted) Navigator.of(context).pop(_done);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.parts.first.name.replaceAll(RegExp(r'\.\d{3}$'), '');
    return AlertDialog(
      title: Text(_error != null ? 'Kurulamadı' : (_done != null ? 'Kuruldu' : 'Kütüphane kuruluyor')),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        if (_error != null)
          Text(_error!)
        else if (_done != null)
          Text('$_done\n\nPaket dosyası artık gerekmiyor; silersen telefonda yer açılır.')
        else ...[
          LinearProgressIndicator(value: _progress),
          const SizedBox(height: 8),
          Text(_progress == null || _progress! >= 0.999
              ? 'Hazırlanıyor…'
              : '%${(_progress! * 100).round()} · internet kullanılmaz'),
        ],
      ]),
      actions: [
        if (_error != null) TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kapat')),
        if (_done != null) ...[
          TextButton(onPressed: () => Navigator.of(context).pop(_done), child: const Text('Kalsın')),
          FilledButton(onPressed: _deleteAndClose, child: const Text('Paketi sil')),
        ],
      ],
    );
  }
}
