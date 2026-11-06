import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_services.dart';
import '../core/user_data.dart';
import '../core/system_channel.dart';
import '../online/online_helper.dart';
import '../rag/mistakes.dart';
import 'widgets.dart';

Widget _header(BuildContext context, String title, IconData icon, String subtitle) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Row(children: [
      Icon(icon, color: theme.colorScheme.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: theme.textTheme.titleMedium),
          Text(subtitle, style: theme.textTheme.bodySmall),
        ]),
      ),
    ]),
  );
}

/// Çevrimiçi yardım ayarları: ne zaman kullanılacağı, sağlayıcı, adres, model, API
/// anahtarı (göster/gizle, yapıştır), web araması, eğitim verisi ve bağlantı denemesi.
class OnlineSection extends StatefulWidget {
  const OnlineSection({super.key, required this.services});
  final AppServices services;

  @override
  State<OnlineSection> createState() => _OnlineSectionState();
}

class _OnlineSectionState extends State<OnlineSection> {
  late final st = widget.services.settings;
  late final _url = TextEditingController(text: st.onlineUrl);
  late final _model = TextEditingController(text: st.onlineModel);
  late final _key = TextEditingController(text: st.onlineKey);
  bool _show = false;
  bool _testing = false;
  String? _result;

  @override
  void dispose() {
    _url.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() => st.setOnline(url: _url.text.trim(), model: _model.text.trim(), key: _key.text.trim());

  Future<void> _test() async {
    await _save();
    setState(() {
      _testing = true;
      _result = null;
    });
    final p = presetFor(st.onlineProvider);
    final m = OnlineModel(
      url: st.onlineUrl.isNotEmpty ? st.onlineUrl : p.url,
      model: st.onlineModel.isNotEmpty ? st.onlineModel : p.model,
      key: st.onlineKey,
    );
    try {
      if (!await hasInternet()) throw OnlineError('İnternet bağlantısı yok.');
      final out = await m.chat('Kısa cevap ver.', '2 + 3 kaç eder? Yalnızca sayıyı yaz.', maxTokens: 300);
      _result = 'Bağlantı çalışıyor (cevap: ${out.length > 40 ? out.substring(0, 40) : out}).';
    } catch (e) {
      _result = 'Olmadı: $e';
    }
    if (mounted) setState(() => _testing = false);
  }

  @override
  Widget build(BuildContext context) {
    final preset = presetFor(st.onlineProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(context, 'Çevrimiçi yardım', Icons.cloud_outlined,
          'İsteğe bağlı: internet varken web araması ve büyük bir modelden ikinci görüş'),
      const Text('Ne zaman kullanılsın?'),
      const SizedBox(height: 6),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'kapali', label: Text('Kapalı')),
          ButtonSegment(value: 'emin_degil', label: Text('Emin değilse')),
          ButtonSegment(value: 'her_soru', label: Text('Her soruda')),
        ],
        selected: {st.onlineMode},
        onSelectionChanged: (v) async {
          await st.setOnlineMode(v.first);
          if (mounted) setState(() {});
        },
      ),
      const SizedBox(height: 4),
      const Text('İnternet yoksa uygulama her zamanki gibi çevrimdışı çalışır. "Her soruda" seçilirse sınav sorusu '
          'çevrimiçi modele de çözdürülür ve cevaplar karşılaştırılır.', style: TextStyle(fontSize: 12)),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Web ve Vikipedi araması'),
        subtitle: const Text('Kitaplarında bulunmayan bilgileri internette arar; bulduklarını kaynağıyla Bilgi Bankası\'na kaydeder.'),
        value: st.webSearch,
        onChanged: (v) async {
          await st.setWebSearch(v);
          if (mounted) setState(() {});
        },
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: preset.id,
        decoration: const InputDecoration(labelText: 'Sağlayıcı'),
        items: [for (final p in onlinePresets) DropdownMenuItem(value: p.id, child: Text(p.label))],
        onChanged: (v) async {
          if (v == null) return;
          final p = presetFor(v);
          _url.text = p.url;
          _model.text = p.model;
          await st.setOnline(provider: v, url: p.url, model: p.model);
          if (mounted) setState(() {});
        },
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _url,
        decoration: const InputDecoration(labelText: 'Adres (URL)', hintText: 'https://…/v1'),
        keyboardType: TextInputType.url,
        onChanged: (_) => _save(),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _model,
        decoration: const InputDecoration(labelText: 'Model adı', hintText: 'ör. gemini-2.5-flash'),
        onChanged: (_) => _save(),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _key,
        obscureText: !_show,
        enableSuggestions: false,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: 'API anahtarı',
          hintText: preset.id == 'gemini' ? 'aistudio.google.com → Get API key' : null,
          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Yapıştır',
              icon: const Icon(Icons.content_paste),
              onPressed: () async {
                final d = await Clipboard.getData(Clipboard.kTextPlain);
                final t = d?.text?.trim() ?? '';
                if (t.isEmpty) return;
                _key.text = t;
                await _save();
                if (mounted) setState(() {});
              },
            ),
            IconButton(
              tooltip: _show ? 'Gizle' : 'Göster',
              icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _show = !_show),
            ),
          ]),
        ),
        onChanged: (_) => _save(),
      ),
      const SizedBox(height: 4),
      const Text('Anahtar yalnızca bu telefonda saklanır; yedek dosyasına da konmaz.', style: TextStyle(fontSize: 12)),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Çevrimiçi modelin cevaplarını eğitim verisine kat'),
        subtitle: const Text('Telefondaki modelle aynı sonuca varan cevaplar, gerekçeleriyle Kaggle eğitimi için saklanır.'),
        value: st.onlineToTraining,
        onChanged: (v) async {
          await st.setOnlineToTraining(v);
          if (mounted) setState(() {});
        },
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _testing ? null : _test,
          icon: _testing
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.wifi_tethering),
          label: const Text('Bağlantıyı dene'),
        ),
      ),
      if (_result != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_result!)),
    ]);
  }
}

/// Yedekle / geri yükle ve Kaggle için eğitim verisini dışa aktar.
class DataSection extends StatefulWidget {
  const DataSection({super.key, required this.services});
  final AppServices services;

  @override
  State<DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends State<DataSection> {
  AppServices get s => widget.services;
  bool _busy = false;

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _work(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      _snack('Olmadı: ${friendlyError(e)}');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _backup() => _work(() async {
        final copy = '${s.docsPath}/yedek-indeks.sqlite';
        s.index.copyTo(copy);
        final dir = s.docsPath;
        final settings = s.settings.exportAll();
        // Büyük dosyalar ekranı dondurmasın diye ayrı iş parçacığında paketlenir.
        final f = File(await writeBackupInIsolate(dir, copy, settings));
        File(copy).deleteSync();
        final ok = await SystemChannel.saveDocument(f.path, f.uri.pathSegments.last);
        f.deleteSync();
        _snack(ok ? 'Yedek kaydedildi.' : 'Yedek kaydedilmedi.');
      });

  Future<void> _restore() => _work(() async {
        final picked = await SystemChannel.pickDocument(any: true);
        if (picked == null) return;
        final dir = s.docsPath, path = picked.path;
        final settings = await restoreBackupInIsolate(dir, path);
        if (settings != null) await s.settings.importAll(settings);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Yedek geri yüklendi'),
            content: const Text('Bilgi bankası, uygulamayı kapatıp yeniden açınca yerine konacak. '
                'Uygulamayı son uygulamalardan tamamen kapatıp yeniden aç.'),
            actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
          ),
        );
      });

  Future<void> _export() => _work(() async {
        final mistakes = [
          for (final m in listMistakes(s.index))
            {
              'soru': m.question,
              'cevap': m.correct,
              'cevap_metni': m.correctText,
              'verilen': m.wrong,
              'gerekce': m.explanation,
              'tur': m.type?.name,
            },
        ];
        final f = s.userData.exportTraining(mistakes: mistakes, includeOnline: s.settings.onlineToTraining);
        final ok = await SystemChannel.saveDocument(f.path, f.uri.pathSegments.last);
        f.deleteSync();
        _snack(ok ? 'Eğitim verisi kaydedildi. Kaggle\'da eğitim defterine ekleyebilirsin.' : 'Kaydedilmedi.');
      });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(context, 'Yedek ve eğitim verisi', Icons.save_outlined,
          'Bilgi bankası, Hata defteri, geçmiş ve ayarlar; Kaggle için öğrenilenler'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.tonalIcon(onPressed: _busy ? null : _backup, icon: const Icon(Icons.backup_outlined), label: const Text('Yedekle')),
        OutlinedButton.icon(onPressed: _busy ? null : _restore, icon: const Icon(Icons.restore), label: const Text('Yedekten geri yükle')),
        OutlinedButton.icon(
          onPressed: _busy ? null : _export,
          icon: const Icon(Icons.school_outlined),
          label: Text('Eğitim verisini dışa aktar (${s.userData.learnedCount})'),
        ),
      ]),
      const SizedBox(height: 6),
      const Text('Yedek dosyasını Drive\'a ya da bilgisayara kaydedersen uygulamayı yeniden kursan da hiçbir şey kaybolmaz.',
          style: TextStyle(fontSize: 12)),
    ]);
  }
}
