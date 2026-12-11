import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../core/edition.dart' show kAppName;
import '../core/model_pack.dart';
import '../core/system_channel.dart';
import 'library_section.dart';
import 'module_home.dart';

enum _Stage { checking, needPack, importing, error }

/// İlk açılış: yapay zeka model paketini (konuşma tanıma, seslendirme, dil
/// modeli, anlam araması) telefona bir kez aktarır. İnternet kullanmaz;
/// paket dosyası telefona daha önce kopyalanmış olmalı.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.services, this.forceReinstall = false});
  final AppServices services;
  final bool forceReinstall;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  _Stage _stage = _Stage.checking;
  double? _fraction;
  String _detail = '';
  String? _error;
  StreamSubscription<({int done, int total})>? _progressSub;

  AppServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }

  /// iPhone'da uygulamanın klasörüne kopyalanmış paket (seçmeden kurulur).
  List<PickedFile> _copied = const [];

  Future<void> _check() async {
    if (!widget.forceReinstall) {
      final pack = await ModelPack.installed();
      if (pack != null) {
        await s.attachModels(pack);
        _goHome();
        return;
      }
    }
    await _findCopied();
    if (mounted) setState(() => _stage = _Stage.needPack);
  }

  Future<void> _findCopied() async {
    if (!Platform.isIOS) return;
    _copied = await ModelPack.findCopiedParts(prefer: 'iphone');
  }

  Future<void> _pickAndImport() async {
    List<PickedFile>? parts;
    try {
      parts = await SystemChannel.pickModelPack();
    } catch (e) {
      _fail('Dosya seçici açılamadı: ${_clean(e)}');
      return;
    }
    if (parts == null || parts.isEmpty || !mounted) return;
    await _import(parts);
  }

  Future<void> _import(List<PickedFile> parts) async {

    // Yer kontrolü
    await s.profile.refreshStorage();
    final total = parts.fold<int>(0, (a, p) => a + (p.size > 0 ? p.size : 0));
    final needMb = (total / (1024 * 1024)).ceil() + 100;
    final free = s.profile.freeStorageMb;
    if (free > 0 && total > 0 && free < needMb) {
      _fail('Telefonda yeterli boş alan yok. Paketi açmak için yaklaşık $needMb MB gerekiyor, $free MB boş. '
          'Biraz yer açıp tekrar dene.');
      return;
    }

    setState(() {
      _stage = _Stage.importing;
      _fraction = 0;
      _detail = 'Paket açılıyor…';
      _error = null;
    });
    _progressSub?.cancel();
    _progressSub = SystemChannel.packProgress.listen((p) {
      if (!mounted) return;
      setState(() {
        _fraction = p.total > 0 ? (p.done / p.total).clamp(0.0, 1.0).toDouble() : null;
        _detail = '${_mb(p.done)} / ${p.total > 0 ? _mb(p.total) : '?'}';
      });
    });

    try {
      await s.releaseModels();
      await ModelPack.removeInstalled();
      final pack = await ModelPack.importParts(parts);
      await s.attachModels(pack);
      await _progressSub?.cancel();
      if (!mounted) return;
      await _offerDelete(parts, total);
      await SystemChannel.releasePack();
      _goHome();
    } catch (e) {
      await _progressSub?.cancel();
      await SystemChannel.releasePack();
      _fail('Model paketi kurulamadı: ${_clean(e)}');
    }
  }

  Future<void> _offerDelete(List<PickedFile> parts, int total) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kurulum tamamlandı'),
        content: Text('Modeller uygulamaya aktarıldı. Seçtiğin paket dosyası artık gerekmiyor. '
            'Silinirse telefonda ${_mb(total)} yer açılır.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kalsın')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Paketi sil')),
        ],
      ),
    );
    if (delete != true) return;
    final n = await SystemChannel.deleteDocuments([for (final p in parts) p.uri]).catchError((_) => 0);
    if (n < parts.length && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(Platform.isIOS
            ? 'Paket dosyası silinemedi; Dosyalar uygulamasından elle silebilirsin.'
            : 'Paket dosyası silinemedi; Dosyalarım > İndirilenler klasöründen elle silebilirsin.'),
      ));
    }
  }

  void _skip() {
    if (s.models == null) {
      s.modelProblem = 'Model paketi kurulmadı: yapay zeka ve sesli özellikler kapalı. '
          'Ayarlar > Model paketi bölümünden kurabilirsin.';
    }
    _goHome();
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _stage = _Stage.error;
      _error = message;
    });
  }

  Future<void> _goHome() async {
    // iPhone: kütüphane paketleri de kopyalandıysa kurulabilecekleri Ayarlar açılır.
    var openSettings = false;
    if (Platform.isIOS && s.libraries.isEmpty) {
      try {
        if ((await findCopiedLibraryParts()).isNotEmpty) openSettings = true;
      } catch (_) {}
    }
    if (!mounted) return;
    // Ana ekran: modül seçimi (Sınav / Eğitim).
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ModuleHome(services: s, openSettings: openSettings)),
    );
  }

  static String _mb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return mb >= 1024 ? '${(mb / 1024).toStringAsFixed(2)} GB' : '${mb.round()} MB';
  }

  static String _clean(Object e) => '$e'.replaceFirst(RegExp(r'^(PlatformException|StateError|Bad state):?\s*'), '');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.school_outlined, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(kAppName, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 24),
                  ...switch (_stage) {
                    _Stage.checking => [const Center(child: CircularProgressIndicator())],
                    _Stage.needPack => _needPack(theme),
                    _Stage.importing => _importing(theme),
                    _Stage.error => _errorView(theme),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _needPack(ThemeData theme) => [
        Text(
          'Son adım: yapay zeka model paketini telefona aktar.',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        Text(
          'Paket; Türkçe konuşmayı anlayan, sesli cevap veren, kitaplarını öğrenip soruları çözen yapay zeka '
          'modellerini içerir. Telefonuna kopyaladığın model paketi dosyasını seç. Paket birkaç parçaysa '
          '(.001, .002…) parçaların hepsini birlikte seç.\n\n'
          '${_recommendedPack()}\n\n'
          'Aktarım birkaç dakika sürer ve internet kullanmaz. Bundan sonra uygulama tamamen çevrimdışı çalışır.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        if (_copied.isNotEmpty) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => _import(_copied),
            icon: const Icon(Icons.download_done),
            label: const Text('Kopyaladığın paketi kur'),
          ),
          const SizedBox(height: 6),
          Text(
            '${_copied.map((p) => p.name).join(', ')} · '
            '${_mb(_copied.fold<int>(0, (a, p) => a + (p.size > 0 ? p.size : 0)))}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _pickAndImport,
            icon: const Icon(Icons.folder_open),
            label: const Text('Başka bir paket seç'),
          ),
        ] else
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _pickAndImport,
            icon: const Icon(Icons.folder_open),
            label: const Text('Model paketini seç'),
          ),
        const SizedBox(height: 8),
        TextButton(onPressed: _skip, child: const Text('Şimdilik atla (yalnızca yazılı arama)')),
      ];

  /// Bu telefona uygun paket: 8 GB RAM'li Samsung'a güçlü (4B), iPhone 12 mini
  /// gibi 4 GB'lık telefonlara dengeli (2B) model.
  String _recommendedPack() {
    final ram = s.profile.totalRamMb;
    if (Platform.isIOS) {
      return 'Bu iPhone için: "egitim-asistani-modeller-iphone.tar".';
    }
    if (ram >= 7 * 1024) {
      return 'Bu telefon için: "egitim-asistani-modeller-samsung.tar" (.001 ve .002 parçalarının ikisini de seç).';
    }
    return 'Bu telefonun belleği ${ram > 0 ? '${(ram / 1024).toStringAsFixed(0)} GB' : 'az'}: '
        '"egitim-asistani-modeller-iphone.tar" (dengeli model) paketini seç.';
  }

  List<Widget> _importing(ThemeData theme) => [
        Text('Modeller telefona aktarılıyor…', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        LinearProgressIndicator(value: _fraction),
        const SizedBox(height: 8),
        Text(
          _fraction == null ? _detail : '$_detail · %${((_fraction ?? 0) * 100).round()}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        const Text('Uygulamayı kapatma. Ekran kararabilir; aktarım sürer.', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => SystemChannel.cancelImport().catchError((_) {}),
          child: const Text('İptal'),
        ),
      ];

  List<Widget> _errorView(ThemeData theme) => [
        Text(_error ?? '', textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
        const SizedBox(height: 16),
        FilledButton(onPressed: _pickAndImport, child: const Text('Paketi yeniden seç')),
        const SizedBox(height: 8),
        TextButton(onPressed: _skip, child: const Text('Şimdilik atla')),
      ];
}
