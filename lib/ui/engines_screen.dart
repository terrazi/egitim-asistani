import 'package:flutter/material.dart';

import '../app_services.dart';
import '../rag/cloud_engines.dart';
import '../core/edition.dart';
import '../rag/local_mode.dart' show localName, localModeLabels;
import 'widgets.dart';

/// Ayarlar > Yapay zeka firmaları ve modelleri.
///
/// Dört firma (Gemini, Claude, ChatGPT, Modal); her firmanın anahtarı ve 6 model
/// yuvası. Her model için "Sınav" ve "Eğitim" işaretleri ile üstünlük sırası
/// girilir. Her firmadan bölüm başına en çok 3 model işaretlenebilir.
class EnginesScreen extends StatefulWidget {
  const EnginesScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<EnginesScreen> createState() => _EnginesScreenState();
}

class _EnginesScreenState extends State<EnginesScreen> {
  AppServices get s => widget.services;
  late EngineConfig _cfg = s.settings.engines;

  /// "firma:yuva" -> deneme sonucu
  final Map<String, String> _tests = {};
  final Set<String> _testing = {};

  Future<void> _save(EngineConfig next) async {
    setState(() => _cfg = next);
    await s.settings.setEngines(next);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _setModel(AiFirm firm, int slot, AiModel next) async {
    final updated = _cfg.withModel(firm, slot, next);
    if (updated == null) {
      _snack('${firm.label}: bir bölüm için en çok ${EngineConfig.maxActive} model işaretlenebilir. '
          'Önce başka bir modelin işaretini kaldır.');
      setState(() {}); // işaret geri alınır
      return;
    }
    await _save(updated);
  }

  Future<void> _test(AiFirm firm, int slot) async {
    final m = _cfg.models[firm]![slot];
    final id = '${firm.name}:$slot';
    if (!m.filled) {
      setState(() => _tests[id] = 'Önce model kimliğini yaz.');
      return;
    }
    setState(() {
      _testing.add(id);
      _tests.remove(id);
    });
    String result;
    try {
      final reply = await s.engines.ask(
        m,
        _cfg.keys[firm] ?? '',
        system: 'Kısa cevap ver.',
        text: 'Yalnızca şunu yaz: tamam',
      );
      result = '✓ Çalışıyor (${reply.length > 40 ? reply.substring(0, 40) : reply})';
    } catch (e) {
      result = '✗ ${friendlyError(e)}';
    }
    if (!mounted) return;
    setState(() {
      _testing.remove(id);
      _tests[id] = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Sınav: tek firma seçiliyse o firmanın dolu yuvaları sırayla, çokluysa işaretliler aynı anda.
    final solver = s.settings.examSolver;
    final solverFirm = AiFirm.values.where((f) => f.name == solver).firstOrNull;
    final sinav = solverFirm == null
        ? _cfg.active(AiScope.sinav)
        : (_cfg.keys[solverFirm]!.isEmpty ? const <AiModel>[] : [for (final m in _cfg.models[solverFirm]!) if (m.filled) m]);
    final egitim = _cfg.active(AiScope.egitim);
    return Scaffold(
      appBar: AppBar(title: const Text('Yapay zeka firmaları')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'Her firmanın anahtarını ve en çok 6 modelini gir. Her model için hangi bölümde kullanılacağını işaretle: '
            'Sınav (soru çözme) ve/veya Eğitim (açıklama, öğretmen). Her firmadan bölüm başına en çok 3 model işaretlenir. '
            '"Üst" sayısı üstünlük sırasıdır: 1 en üst.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text('Sınav sorularını kim çözsün', style: theme.textTheme.titleMedium),
          DropdownButton<String>(
            key: const Key('examSolver'),
            isExpanded: true,
            value: solver,
            items: const [
              DropdownMenuItem(value: 'gemini', child: Text('Yalnız Gemini (Google)')),
              DropdownMenuItem(value: 'claude', child: Text('Yalnız Claude (Anthropic)')),
              DropdownMenuItem(value: 'openai', child: Text('Yalnız ChatGPT (OpenAI)')),
              DropdownMenuItem(value: 'modal', child: Text('Yalnız Modal (kendi sunucunuz)')),
              DropdownMenuItem(value: 'multi', child: Text('Çoklu — “Sınav” işaretli modellerin hepsi, aynı anda')),
            ],
            onChanged: (v) async {
              if (v == null) return;
              await s.settings.setExamSolver(v);
              if (mounted) setState(() {});
            },
          ),
          Text(
            solverFirm == null
                ? '“Sınav” işaretli modellerin hepsine soru aynı anda gider.'
                : 'Yalnız ${solverFirm.label}: anahtarı ve kimliği dolu modelleri yuva sırasıyla denenir; '
                    'biri cevap veremezse sıradakine geçilir (“Sınav” işareti aranmaz).',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Sınav: ${sinav.isEmpty ? (solverFirm == null ? 'işaretli model yok' : 'seçili firmanın anahtarı ya da modeli girilmemiş') : (solverFirm == null ? sinav.map((m) => '${m.label} [${m.rank}]').join(', ') : sinav.map((m) => m.label).join(' → '))}\n'
                'Eğitim: ${egitim.isEmpty ? 'işaretli model yok (Modal / telefondaki model kullanılır)' : egitim.map((m) => '${m.label} [${m.rank}]').join(', ')}'
                '${s.settings.cloudEnabled ? '' : '\n\nUyarı: Ayarlar > "İnternetteki güçlü modeli kullan" kapalı; bu modellere soru gitmez.'}',
              ),
            ),
          ),
          for (final firm in AiFirm.values) _firm(firm),
          _localCard(theme),
          const SizedBox(height: 8),
          Text('Sınav: birden çok model aynı anda', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Sınav için işaretli modellerin hepsine soru aynı anda gider. İlk gelen cevap gösterilir ve okunur.',
            style: theme.textTheme.bodySmall,
          ),
          _NumberTile(
            title: 'Değerlendirilecek cevap sayısı',
            subtitle: '1: yalnız ilk gelen cevap. 2 ve üzeri: sonraki gelen cevaplar da üstünlüğe göre değerlendirilir. '
                'En üst sıradaki modelin her zaman beklenmesi için işaretli model sayısına eşitle.',
            value: _cfg.raceCount,
            min: 1,
            max: 12,
            onChanged: (v) => _save(_cfg.withRace(count: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Üst sıradaki model gelince cevabı değiştir'),
            subtitle: const Text('Üstünlük sırası daha yüksek model sonradan cevap verirse gösterilen cevap onunla değişir.'),
            value: _cfg.raceOverride,
            onChanged: (v) => _save(_cfg.withRace(override: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cevap değişince yeniden sesli oku'),
            value: _cfg.raceReread,
            onChanged: _cfg.raceOverride ? (v) => _save(_cfg.withRace(reread: v)) : null,
          ),
          _NumberTile(
            title: 'Üst modeller için en çok bekleme (sn)',
            subtitle: 'İlk cevaptan sonra daha üst sıradaki modeller en çok bu kadar beklenir. 0: beklenmez.',
            value: _cfg.raceWaitSeconds,
            min: 0,
            max: 600,
            step: 5,
            onChanged: (v) => _save(_cfg.withRace(waitSeconds: v)),
          ),
        ],
      ),
    );
  }

  /// Yerel model (telefondaki dil modeli) listede: yeri kullanıcı seçer (Windows: Ayarlar > Yapay zeka > Yerel model).
  Widget _localCard(ThemeData theme) {
    final mode = s.settings.localMode;
    final ready = s.llm != null;
    // Yerel model neden cevap vermiyor / ne zaman sorulur (kartın altında kısa)
    final String why;
    if (!ready) {
      why = s.llmSuspended ? 'model kapatıldı (yüklenirken program kapandı): Ayarlar > Dil modelini yeniden dene' : 'model kurulu değil';
    } else if (mode == 'off' || mode == 'only') {
      why = '';
    } else if (s.activeModels(AiScope.sinav).isEmpty) {
      why = 'öteki model girilmemiş: Sınav\'da yalnız yerel model sorulur';
    } else if (mode == 'fallback') {
      why = 'internet ve öteki modeller çalışırken sorulmaz';
    } else {
      why = '';
    }
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ExpansionTile(
        key: const Key('localModel'),
        title: const Text(localName),
        subtitle: Text('${localModeLabels[mode]}${why.isEmpty ? '' : ' · $why'}', maxLines: 3, overflow: TextOverflow.ellipsis),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text('Yerel yapay zekanın sırası', style: theme.textTheme.titleSmall),
          DropdownButton<String>(
            key: const Key('localMode'),
            isExpanded: true,
            value: mode,
            items: [
              for (final m in const ['fallback', 'first', 'last', 'only', 'off'])
                DropdownMenuItem(value: m, child: Text(localModeLabels[m]!, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) async {
              if (v == null) return;
              await s.settings.setLocalMode(v);
              if (mounted) setState(() {});
            },
          ),
          Text(
            'İlk sırada: önce yerel modelin cevabı okunur; ötekilerin cevabı gelince cevap onunla yenilenir (farklıysa yeniden okunur). '
            'Son sırada: önce ötekilerin cevabı okunur, en son yerel modelin cevabı beklenir ve farklı dediği sorular söylenir. '
            'Yalnız ötekilere ulaşılamazsa: internet ya da anahtar yoksa yerel model cevaplar. Yalnız yerel model: Gemini, Claude, '
            'ChatGPT ve Modal hiç sorulmaz; her şey telefonda, internetsiz yapılır. Sınav ve Eğitim bölümlerinde geçerlidir.\n\n'
            'Yerel model resim göremez: kameradan gelen sorunun telefonda okunan yazısını, PDF\'in yazısını ya da sesle okunan soruyu '
            'çözer; şekilli, grafikli sorularda ya da yazısı okunamayan karede cevap veremez. İnternetteki modellerden zayıftır.\n\n'
            '${ready ? 'Model: ${s.models?.llmName ?? ''}.' : 'Model kurulu değil: Ayarlar > Model paketi bölümünden kurun.'} '
            'Ayarlar > Telefondaki model > “Yapay zeka açıklasın” kapalıysa Eğitim\'de yerel model öğretmen olarak kullanılmaz.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _firm(AiFirm firm) {
    final models = _cfg.models[firm]!;
    final hasKey = _cfg.keys[firm]!.isNotEmpty;
    final marked = models.where((m) => m.filled && (m.sinav || m.egitim)).length;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ExpansionTile(
        title: Text(firm.label),
        subtitle: Text(hasKey ? '$marked model işaretli' : '${firm.keyLabel} girilmedi'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          _TextRow(
            key: ValueKey('key-${firm.name}'),
            label: firm.keyLabel,
            hint: firm.keyHint,
            value: _cfg.keys[firm]!,
            onChanged: (v) => _save(_cfg.withKey(firm, v)),
          ),
          if (firm == AiFirm.modal)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Adres "/v1" ile bitiyorsa kendi görme sunucun (Qwen3-VL) kullanılır ve kamera karesi görüntü olarak gider. '
                'Diğer adresler kendi materyalinden cevaplayan "sor" adresi sayılır (yalnız metin).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          for (var i = 0; i < models.length; i++) _slot(firm, i, models[i]),
        ],
      ),
    );
  }

  Widget _slot(AiFirm firm, int i, AiModel m) {
    final id = '${firm.name}:$i';
    final result = _tests[id];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 6),
          Text('${i + 1}. model', style: Theme.of(context).textTheme.labelLarge),
          _TextRow(
            key: ValueKey('id-$id'),
            label: 'Model kimliği',
            hint: 'ör. ${_example(firm)}',
            value: m.id,
            // Kimlik silinirse işaretler de kalkar (boş yuva işaretli kalmasın).
            onChanged: (v) => _setModel(
              firm,
              i,
              v.trim().isEmpty ? m.copyWith(id: '', sinav: false, egitim: false) : m.copyWith(id: v.trim()),
            ),
          ),
          _TextRow(
            key: ValueKey('name-$id'),
            label: 'Ad (isteğe bağlı)',
            hint: '',
            value: m.name,
            onChanged: (v) => _setModel(firm, i, m.copyWith(name: v.trim())),
          ),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                // Yalnız Eğitim sürümünde bu işaret Asistan'ın (soru çözme) modellerini seçer
                label: const Text(kSinav ? 'Sınav' : 'Asistan'),
                selected: m.sinav,
                onSelected: m.filled ? (v) => _setModel(firm, i, m.copyWith(sinav: v)) : null,
              ),
              if (kEgitim)
              FilterChip(
                label: const Text('Eğitim'),
                selected: m.egitim,
                onSelected: m.filled ? (v) => _setModel(firm, i, m.copyWith(egitim: v)) : null,
              ),
              const Text('Üst:'),
              DropdownButton<int>(
                value: m.rank.clamp(1, 9).toInt(),
                items: [for (var r = 1; r <= 9; r++) DropdownMenuItem<int>(value: r, child: Text('$r'))],
                onChanged: (v) => v == null ? null : _setModel(firm, i, m.copyWith(rank: v)),
              ),
              OutlinedButton(
                onPressed: _testing.contains(id) ? null : () => _test(firm, i),
                child: Text(_testing.contains(id) ? 'Deneniyor…' : 'Dene'),
              ),
            ],
          ),
          if (result != null) Text(result, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  static String _example(AiFirm firm) => switch (firm) {
        AiFirm.gemini => 'gemini-3.8-flash',
        AiFirm.claude => 'claude-sonnet-5-5',
        AiFirm.openai => 'gpt-5.1',
        AiFirm.modal => 'qwen-vision',
      };
}

/// Yazı alanı: her değişiklik anında kaydedilir (ekrandan çıkınca yazılan anahtar kaybolmasın).
class _TextRow extends StatefulWidget {
  const _TextRow({super.key, required this.label, required this.hint, required this.value, required this.onChanged});
  final String label;
  final String hint;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_TextRow> createState() => _TextRowState();
}

class _TextRowState extends State<_TextRow> {
  late final TextEditingController _c = TextEditingController(text: widget.value);
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);

  void _onFocus() {
    if (!_focus.hasFocus) _commit();
  }

  void _commit() {
    if (_c.text.trim() != widget.value.trim()) widget.onChanged(_c.text);
  }

  @override
  void didUpdateWidget(covariant _TextRow old) {
    super.didUpdateWidget(old);
    // Kayıt reddedildiyse ya da değer dışarıdan değiştiyse alan güncellenir.
    if (!_focus.hasFocus && _c.text.trim() != widget.value.trim()) _c.text = widget.value;
  }

  @override
  void dispose() {
    _focus.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: TextField(
          controller: _c,
          focusNode: _focus,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _commit(),
          onSubmitted: (_) => _commit(),
          decoration: InputDecoration(labelText: widget.label, hintText: widget.hint, isDense: true),
        ),
      );
}

/// Sayı ayarı: eksi / artı düğmeleriyle.
class _NumberTile extends StatelessWidget {
  const _NumberTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
  });
  final String title;
  final String subtitle;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: value <= min ? null : () => onChanged((value - step).clamp(min, max).toInt()),
            ),
            Text('$value', style: Theme.of(context).textTheme.titleMedium),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: value >= max ? null : () => onChanged((value + step).clamp(min, max).toInt()),
            ),
          ],
        ),
      );
}
