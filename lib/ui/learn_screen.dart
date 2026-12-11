import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../app_services.dart';
import '../core/system_channel.dart';
import '../rag/cloud_engines.dart';
import '../rag/learn_deck.dart';
import '../rag/llm_engine.dart';
import '../rag/local_mode.dart' show localName, localTutorPosition;
import '../rag/question_import.dart';
import 'widgets.dart';
import 'shell_nav.dart';

/// Öğrenme modu (Eğitim modülü): yapay zeka KULLANICIYA soru sorar.
/// Havuzdan (gömülü çıkmış sorular) karışık sırayla soru gelir, kullanıcı şık
/// işaretler, doğru/yanlış anında gösterilir. "Açıkla" ile Ayarlar'da Eğitim
/// için işaretlenen yapay zeka (yoksa Modal, o da yoksa telefondaki model)
/// nedenini anlatır; kullanıcı aynı soru hakkında ek soru sorabilir.
/// İlerleme (ders başına başarı, yanlışlar) kalıcıdır; "Yanlışlarım" kipinde
/// yalnız yanlış cevaplanan sorular tekrar sorulur.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key, required this.services, this.poolText});
  final AppServices services;

  /// Soru havuzu (JSON satırları). Verilmezse gömülü havuz (assets/quiz/sorular.jsonl) okunur.
  final String? poolText;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _Q {
  _Q({
    required this.course,
    required this.sinav,
    required this.answer,
    required this.stem,
    required this.options,
    this.byAi = false,
  }) : key = learnKey(course, sinav, stem);
  final String course;
  final String sinav;

  /// Dosyadan yüklenen soru: cevabı dosyada yoktu, yapay zeka buldu.
  final bool byAi;
  final String answer; // 'A'..'E'
  final String stem;
  final Map<String, String> options;
  final String key;
}

/// Açıklama bölümündeki bir konuşma satırı.
class _Turn {
  const _Turn(this.text, {this.mine = false, this.by});
  final String text;
  final bool mine;

  /// Cevabı veren model (kullanıcı satırında null).
  final String? by;
}

class _LearnScreenState extends State<LearnScreen> {
  AppServices get s => widget.services;

  List<_Q> _all = const [];
  List<String> _courses = const [];
  String? _course; // null = tüm dersler
  bool _onlyWrong = false; // yalnız yanlışlarım
  bool _loaded = false;

  /// Dosyadan soru yüklenirken gösterilen durum (yükleme yoksa null).
  String? _importNote;

  List<_Q> _pool = const [];
  LearnDeck _deck = LearnDeck(0);
  late final LearnProgress _progress = LearnProgress.decode(s.settings.learnProgress);
  int _sessionCorrect = 0;
  int _sessionTotal = 0;

  _Q? _current;
  String? _selected; // seçilen şık
  bool _result = false; // sonuç gösterildi mi
  bool _explaining = false;
  final List<_Turn> _talk = [];
  final _followUp = TextEditingController();
  final _scroll = ScrollController();
  int _run = 0; // süren açıklama isteğini geçersiz kılmak için

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _followUp.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Programla gelen soruların satırları (gömülü havuz).
  String _builtinText = '';

  Future<void> _load() async {
    final list = <_Q>[];
    await null; // ilk kare çizilsin (initState içinde setState çağrılmasın)
    try {
      var raw = widget.poolText ?? await rootBundle.loadString('assets/quiz/sorular.jsonl');
      if (widget.poolText == null) {
        // Kişisel soru dosyası: kullanıcının kendi gönderdiği dosyalardan hazırlanan setler (yalnız kendi kopyasında bulunur; yoksa atlanır)
        try {
          raw = '$raw\n${await rootBundle.loadString('assets/quiz/kisisel_sorular.jsonl')}';
        } catch (_) {}
      }
      _builtinText = raw; // mükerrer ayıklamada programla gelen sorular da sayılır
      for (final line in raw.split('\n')) {
        if (line.trim().isEmpty) continue;
        try {
          list.add(_parse(jsonDecode(line) as Map<String, dynamic>));
        } catch (_) {}
      }
    } catch (_) {}
    // Kullanıcının dosyadan yüklediği sorular (ders adı = dosya adı).
    for (final line in s.settings.userQuestions.split('\n')) {
      if (line.trim().isEmpty) continue;
      try {
        list.add(_parse(jsonDecode(line) as Map<String, dynamic>));
      } catch (_) {}
    }
    _all = list.where((q) => q.options.length >= 2 && q.options.containsKey(q.answer)).toList();
    _courses = ({for (final q in _all) q.course}.toList())..sort();
    if (_course != null && !_courses.contains(_course)) _course = null;
    if (!mounted) return;
    setState(() => _loaded = true);
    _rebuildPool();
  }

  static final _optRe = RegExp(r'^\s*([A-E])\)\s*(.*)$');

  _Q _parse(Map<String, dynamic> r) {
    final text = (r['text'] ?? '').toString();
    final stemLines = <String>[];
    final options = <String, String>{};
    String? cur;
    for (final ln in text.split('\n')) {
      final m = _optRe.firstMatch(ln);
      if (m != null) {
        cur = m.group(1);
        options[cur!] = m.group(2)!.trim();
      } else if (cur != null) {
        options[cur] = '${options[cur]} ${ln.trim()}'.trim();
      } else {
        stemLines.add(ln.trim());
      }
    }
    final stem = stemLines.join(' ').trim().replaceFirst(RegExp(r'^\d+\.\s*'), '');
    return _Q(
      course: (r['course'] ?? '').toString(),
      sinav: (r['sinav'] ?? '').toString(),
      answer: (r['answer'] ?? '').toString(),
      stem: stem,
      options: options,
      byAi: (r['by'] ?? '').toString() == 'ai',
    );
  }

  /// Ders ve kip (tümü / yalnız yanlışlarım) değişince soru destesi yeniden kurulur.
  void _rebuildPool() {
    _pool = [
      for (final q in _all)
        if ((_course == null || q.course == _course) && (!_onlyWrong || _progress.wrong.contains(q.key))) q,
    ];
    _deck = LearnDeck(_pool.length);
    _next();
  }

  void _next() {
    _run++;
    final was = _current;
    if (_onlyWrong && was != null && !_progress.wrong.contains(was.key)) {
      // Doğru cevaplanan soru tekrar listesinden çıktı: deste kalan yanlışlarla yeniden kurulur.
      _pool = [
        for (final q in _pool)
          if (_progress.wrong.contains(q.key)) q,
      ];
      _deck = LearnDeck(_pool.length);
    }
    final i = _deck.next();
    setState(() {
      _current = i == null ? null : _pool[i];
      _selected = null;
      _result = false;
      _explaining = false;
      _talk.clear();
      _followUp.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _speakQuestion();
  }

  /// Sonuç, açıklama ya da yeni cevap ekranın altında kalmasın: sona kaydırır.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  String _questionSpeech(_Q q) {
    final buf = StringBuffer(q.stem);
    for (final l in const ['A', 'B', 'C', 'D', 'E']) {
      if (q.options.containsKey(l)) buf.write('. $l şıkkı: ${q.options[l]}');
    }
    return buf.toString();
  }

  void _speakQuestion() {
    final q = _current;
    if (q == null) return;
    // Sesli mod ve otomatik okuma açıksa soruyu sesli oku (model paketi varsa).
    final mode = s.settings.interactionMode;
    final speak = mode == 'sesli' || (mode == 'hibrit' && s.settings.autoSpeak);
    if (!speak) return;
    s.tts?.speak(_questionSpeech(q));
  }

  void _speakForce() {
    final q = _current;
    if (q != null) s.tts?.speak(_questionSpeech(q));
  }

  void _choose(String letter) {
    final q = _current;
    if (_result || q == null) return;
    final right = letter == q.answer;
    setState(() {
      _selected = letter;
      _result = true;
      _sessionTotal++;
      if (right) _sessionCorrect++;
      _progress.record(course: q.course, key: q.key, isCorrect: right);
    });
    s.settings.setLearnProgress(_progress.encode());
    _reveal();
    if (s.tts != null && (s.settings.interactionMode != 'goruntulu')) {
      s.tts!.speak(right ? 'Doğru.' : 'Yanlış. Doğru cevap ${q.answer} şıkkı.');
    }
    // Ayarda "otomatik açıkla" açıksa, butona basmadan açıklamayı getir.
    if (s.settings.autoExplain) {
      _explain();
    }
  }

  String _questionText(_Q q) {
    final opts = const ['A', 'B', 'C', 'D', 'E']
        .where((l) => q.options.containsKey(l))
        .map((l) => '$l) ${q.options[l]}')
        .join('\n');
    return 'Soru: ${q.stem}\n$opts';
  }

  /// Yerel modelin öğretmen sırasındaki yeri: 'first', 'last' ya da null (Ayarlar > Yapay zeka firmaları > Yerel model; Windows:
  /// tutor_position). Telefonda "Yapay zeka açıklasın" kapalıysa yerel model öğretmen olarak kullanılmaz (eski davranış).
  String? get _localPosition {
    final position = localTutorPosition(s.localMode);
    if (position == 'only') return position; // "Yalnız yerel model" kullanıcının açık seçimi
    return s.settings.aiAnswers ? position : null;
  }

  /// Öğretmene (seçili yapay zekaya) sorar. Sıra: Ayarlar'da Eğitim için işaretli modeller (üstünlük sırasıyla) → Modal (kendi
  /// materyalin); yerel model ayardaki yerine göre önce ya da sona eklenir. Dönüş: (cevap, cevaplayan); hiçbiri yoksa null.
  Future<({String text, String by})?> _tutor(String prompt) async {
    final position = _localPosition;
    if (position == 'only') return _localTutor(prompt); // öteki modeller sorulmaz
    if (position == 'first') {
      final local = await _localTutor(prompt);
      if (local != null) return local;
    }
    final models = s.activeModels(AiScope.egitim);
    if (models.isNotEmpty) {
      try {
        final r = await firstAnswer(models, (m) => s.askModel(m, system: egitimSystem, text: prompt));
        return (text: r.text, by: r.model.label);
      } catch (_) {}
    }
    if (s.cloudReady) {
      try {
        final a = await s.cloudAnswerer.answer(prompt);
        if (a.displayText.trim().isNotEmpty) return (text: a.displayText.trim(), by: 'Modal (kendi materyalin)');
      } catch (_) {}
    }
    if (position == 'last') return _localTutor(prompt);
    return null;
  }

  /// Telefondaki modelin (yerel model, internetsiz) açıklaması; veremezse null.
  Future<({String text, String by})?> _localTutor(String prompt) async {
    final llm = s.llm;
    if (llm == null) return null;
    try {
      final buf = StringBuffer();
      await for (final piece in llm.chat(
        [const ChatTurn(TurnRole.system, egitimSystem), ChatTurn(TurnRole.user, prompt)],
        maxTokens: 320,
      )) {
        buf.write(piece);
      }
      final text = stripReasoning(buf.toString());
      if (text.isNotEmpty) return (text: text, by: '$localName (çevrimdışı)');
    } catch (_) {}
    return null;
  }

  // ------------------------------------------------------------ dosyadan soru yükleme

  /// Yüklenen soruları düzenlemek / çözmek için Eğitim'e işaretli modele sorar.
  Future<String?> _askAi(String prompt, String system) async {
    final models = s.activeModels(AiScope.egitim);
    if (models.isEmpty) return null;
    try {
      final r = await firstAnswer(models, (m) => s.askModel(m, system: system, text: prompt));
      return r.text;
    } catch (_) {
      return null;
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 8)));
  }

  /// "Kendi sorularım": yüklenen setler (silinebilir) ve dosya seçme.
  Future<void> _myQuestions() async {
    final sets = userQuestionSets(s.settings.userQuestions);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kendi sorularım'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Soruların olduğu dosyayı seç (PDF, Word ya da metin). Uygulama soruları kendisi ayırır, '
                  'düzenler ve metne çevirir; cevap anahtarı varsa onu kullanır, yoksa soruları yapay zekaya çözdürür. '
                  'Yüklenen sorular ders listesinde dosyanın adıyla görünür.'),
              for (final e in sets.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.key),
                  subtitle: Text('${e.value} soru'),
                  trailing: IconButton(
                    tooltip: 'Sil',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => Navigator.of(ctx).pop('sil:${e.key}'),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Kapat')),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop('sec'),
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Dosya seç'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'sec') {
      await _importFile();
    } else if (action.startsWith('sil:')) {
      final course = action.substring(4);
      await s.settings.setUserQuestions(removeUserQuestionSet(s.settings.userQuestions, course));
      await _load();
      _snack('"$course" soruları silindi.');
    }
  }

  Future<void> _importFile() async {
    ({String path, String name, String ext})? picked;
    try {
      picked = await SystemChannel.pickDocument();
    } catch (e) {
      _snack('Dosya seçilemedi: ${friendlyError(e)}');
    }
    if (picked == null) return;
    if (!{'pdf', 'docx', 'txt'}.contains(picked.ext)) {
      _snack('Bu dosya türü desteklenmiyor. PDF, Word (.docx) ya da metin (.txt) seç.');
      return;
    }
    final name = picked.name;
    setState(() => _importNote = 'Dosya okunuyor…');
    try {
      if (picked.ext == 'pdf') {
        final pages = await s.ingestor.readPdfPageTexts(picked.path);
        // Açıköğretim çıkmış soru PDF'leri: numara ve harf ayrı satırda, cevap anahtarı sınavın sonunda
        await importText(pages.join('\n'), name, parsed: trailingLayout(pages) ? parseTrailing(pages) : null);
      } else {
        await importText(await s.ingestor.readAllText(picked.path, picked.ext), name);
      }
    } catch (e) {
      _snack('Dosya okunamadı: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _importNote = null);
    }
  }

  /// Dosya metnindeki soruları havuza ekler ve sonucu bildirir (sınamalar da bunu çağırır).
  @visibleForTesting
  Future<void> importText(String text, String fileName, {List<ImportedQuestion>? parsed}) async {
    final canAsk = s.activeModels(AiScope.egitim).isNotEmpty;
    final report = await importQuestions(
      text,
      parsed: parsed,
      ask: canAsk ? _askAi : null,
      progress: (note) {
        if (mounted) setState(() => _importNote = note);
      },
    );
    final ready = report.questions.where((q) => q.answer.isNotEmpty).toList();
    if (ready.isEmpty) {
      _snack(report.found == 0
          ? 'Dosyada çoktan seçmeli soru bulunamadı.'
          : '${report.found} soru bulundu ama cevapları belirlenemedi. Dosyada cevap anahtarı yoksa soruları çözmesi için '
              'Ayarlar > Yapay zeka firmaları ve modelleri bölümünde bir modeli Eğitim için işaretle.');
      return;
    }
    final course = questionSetName(fileName);
    final merged = mergeUserQuestionsReport(s.settings.userQuestions, course, ready, builtin: _builtinText);
    if (merged.added == 0) {
      _snack('Bu dosyadaki ${merged.duplicates} sorunun hepsi programda zaten var (programla gelen ya da daha önce yüklenen sorular); '
          'yeni soru eklenmedi.');
      return;
    }
    await s.settings.setUserQuestions(merged.text);
    _course = course; // yüklenen sorular hemen sorulmaya başlar
    _onlyWrong = false;
    await _load();
    final detail = [
      if (report.fromKey > 0) '${report.fromKey} sorunun cevabı dosyadan alındı',
      if (report.solved > 0) '${report.solved} soruyu yapay zeka çözdü',
      if (report.unanswered > 0) '${report.unanswered} soru cevabı bulunamadığı için eklenmedi',
      if (merged.duplicates > 0) '${merged.duplicates} soru programda zaten olduğu için yeniden eklenmedi',
      if (report.usedAi) 'sorular yapay zekayla düzenlendi',
    ].join('; ');
    _snack('"$course": ${merged.added} soru eklendi${detail.isEmpty ? '' : ' ($detail)'}.');
  }

  Future<void> _explain() async {
    final q = _current;
    if (q == null || _explaining) return;
    final run = ++_run;
    setState(() => _explaining = true);
    _reveal();
    final chosen = _selected;
    final prompt = '${_questionText(q)}\n\n'
        'Bu sorunun doğru cevabı ${q.answer} şıkkıdır. '
        '${chosen != null && chosen != q.answer ? 'Öğrenci $chosen şıkkını seçti (yanlış). ' : 'Öğrenci doğru cevapladı. '}'
        'Doğru cevabın neden doğru olduğunu ve gerekiyorsa seçilen şıkkın neden yanlış olduğunu kısaca açıkla.';
    final r = await _tutor(prompt);
    if (!mounted || run != _run) return;
    setState(() {
      _explaining = false;
      _talk.add(r == null
          ? const _Turn('Açıklama alınamadı. İnternet bağlantını ve Ayarlar > Yapay zeka firmaları bölümünde '
              'Eğitim için işaretli modeli kontrol et; çevrimdışı açıklama için model paketi kurulu olmalı.')
          : _Turn(r.text, by: r.by));
    });
    _reveal();
    if (r != null && (s.settings.autoSpeak || s.settings.interactionMode == 'sesli')) {
      s.tts?.speak(r.text);
    }
  }

  /// Aynı soru hakkında ek soru ("Anlamadım, B neden olmaz?").
  Future<void> _ask() async {
    final q = _current;
    final text = _followUp.text.trim();
    if (q == null || text.isEmpty || _explaining) return;
    final run = ++_run;
    final earlier = [
      for (final t in _talk) '${t.mine ? 'Öğrenci' : 'Öğretmen'}: ${t.text}',
    ].join('\n');
    setState(() {
      _talk.add(_Turn(text, mine: true));
      _followUp.clear();
      _explaining = true;
    });
    final prompt = '${_questionText(q)}\nDoğru cevap: ${q.answer} şıkkı.\n\n'
        '${earlier.isEmpty ? '' : 'Şimdiye kadarki konuşma:\n$earlier\n\n'}'
        'Öğrencinin yeni sorusu: $text';
    final r = await _tutor(prompt);
    if (!mounted || run != _run) return;
    setState(() {
      _explaining = false;
      _talk.add(r == null ? const _Turn('Cevap alınamadı; birazdan tekrar dene.') : _Turn(r.text, by: r.by));
    });
    _reveal();
    if (r != null && (s.settings.autoSpeak || s.settings.interactionMode == 'sesli')) {
      s.tts?.speak(r.text);
    }
  }

  Future<void> _resetProgress() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İlerleme sıfırlansın mı?'),
        content: const Text('Ders başarıların ve yanlışlar listen silinir. Sorular silinmez.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sıfırla')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _progress.reset();
      _sessionCorrect = 0;
      _sessionTotal = 0;
      _onlyWrong = false;
    });
    await s.settings.setLearnProgress(_progress.encode());
    _rebuildPool();
  }

  /// Açıklamayı kimin yapacağı (ekranda bilgi olarak gösterilir).
  String get _tutorName {
    if (_localPosition == 'only') return s.llm == null ? 'yok (yerel model kurulu değil)' : '$localName (çevrimdışı)';
    final position = s.llm == null ? null : _localPosition;
    if (position == 'first') return '$localName (çevrimdışı), sonra ötekiler';
    final models = s.activeModels(AiScope.egitim);
    if (models.isNotEmpty) return models.first.label;
    if (s.cloudReady) return 'Modal (kendi materyalin)';
    if (position == 'last') return '$localName (çevrimdışı)';
    return 'yok (Ayarlar > Yapay zeka firmaları)';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _current;
    final stat = _course == null ? null : _progress.stats[_course];
    return Scaffold(
      appBar: AppBar(
        leading: ShellNav.leadingOf(context),
        title: const Text('Öğrenme'),
        actions: [
          if (s.tts != null)
            IconButton(
              tooltip: 'Soruyu sesli oku',
              icon: const Icon(Icons.volume_up_outlined),
              onPressed: q == null ? null : _speakForce,
            ),
          IconButton(
            tooltip: 'Kendi sorularım (dosyadan soru yükle)',
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: _importNote != null ? null : _myQuestions,
          ),
          IconButton(
            tooltip: 'İlerlemeyi sıfırla',
            icon: const Icon(Icons.restart_alt),
            onPressed: _progress.total == 0 ? null : _resetProgress,
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              children: [
                if (_importNote != null) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 6),
                  Text(_importNote ?? '', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    const Icon(Icons.psychology_alt_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Yapay zeka sana soru soruyor. Şıkkı seç; doğru/yanlış hemen görünür, '
                        '"Açıkla" ile nedenini öğren. Öğretmen: $_tutorName',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _ProgressCard(
                  sessionCorrect: _sessionCorrect,
                  sessionTotal: _sessionTotal,
                  overallPercent: stat?.percent ?? _progress.percent,
                  overallTotal: stat?.total ?? _progress.total,
                  wrong: _progress.wrong.length,
                ),
                const SizedBox(height: 12),
                DropdownButton<String?>(
                  isExpanded: true,
                  value: _course,
                  hint: const Text('Tüm dersler'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Tüm dersler')),
                    for (final c in _courses)
                      DropdownMenuItem<String?>(value: c, child: Text(c, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (c) {
                    _course = c;
                    _rebuildPool();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text('Yalnız yanlışlarımı sor (${_progress.wrong.length})'),
                  subtitle: const Text('Yanlış cevapladığın sorular, doğru cevaplayana kadar tekrar gelir.'),
                  value: _onlyWrong,
                  onChanged: (v) {
                    _onlyWrong = v;
                    _rebuildPool();
                  },
                ),
                const SizedBox(height: 8),
                if (q == null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(_onlyWrong
                          ? 'Tekrar edilecek yanlış soru kalmadı. Tebrikler!'
                          : 'Bu derste soru bulunamadı.'),
                    ),
                  )
                else ...[
                  _QuestionCard(q: q, selected: _selected, result: _result, onChoose: _choose),
                  const SizedBox(height: 12),
                  if (_result) ...[
                    _ResultBanner(correct: _selected == q.answer, answer: q.answer),
                    const SizedBox(height: 12),
                    for (final t in _talk) _TalkBubble(turn: t),
                    if (_explaining)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Row(children: [
                          SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 10),
                          Text('Öğretmen açıklıyor…'),
                        ]),
                      )
                    else if (_talk.isEmpty)
                      FilledButton.tonalIcon(
                        onPressed: _explain,
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('Açıkla'),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _followUp,
                              minLines: 1,
                              maxLines: 3,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _ask(),
                              decoration: const InputDecoration(
                                hintText: 'Anlamadığın yeri sor…',
                                isDense: true,
                              ),
                            ),
                          ),
                          IconButton(tooltip: 'Sor', icon: const Icon(Icons.send), onPressed: _ask),
                        ],
                      ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _next,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(_deck.remaining == 0 ? 'Sonraki soru (yeni tur)' : 'Sonraki soru'),
                    ),
                  ],
                ],
              ],
            ),
    );
  }
}

/// Bu oturum ve genel başarı özeti.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.sessionCorrect,
    required this.sessionTotal,
    required this.overallPercent,
    required this.overallTotal,
    required this.wrong,
  });
  final int sessionCorrect;
  final int sessionTotal;
  final int overallPercent;
  final int overallTotal;
  final int wrong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bu oturum: $sessionCorrect / $sessionTotal doğru   ·   Genel: %$overallPercent ($overallTotal soru)   ·   '
              'Tekrar bekleyen: $wrong',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: overallTotal == 0 ? 0 : overallPercent / 100),
          ],
        ),
      ),
    );
  }
}

/// Açıklama konuşmasındaki bir satır (öğretmen ya da öğrenci).
class _TalkBubble extends StatelessWidget {
  const _TalkBubble({required this.turn});
  final _Turn turn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: turn.mine ? theme.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(turn.mine ? 'Sen' : (turn.by == null ? 'Açıklama' : 'Açıklama · ${turn.by}'),
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            SelectableText(turn.text),
          ],
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.q, required this.selected, required this.result, required this.onChoose});
  final _Q q;
  final String? selected;
  final bool result;
  final void Function(String letter) onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final letters = const ['A', 'B', 'C', 'D', 'E'].where((l) => q.options.containsKey(l)).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 8, children: [
              Chip(label: Text(q.course, overflow: TextOverflow.ellipsis), visualDensity: VisualDensity.compact),
              if (q.sinav.isNotEmpty)
                Chip(label: Text(q.sinav == 'ara' ? 'Ara sınav' : 'Final'), visualDensity: VisualDensity.compact),
              if (q.byAi)
                const Chip(label: Text('Cevabı yapay zeka buldu'), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 8),
            Text(q.stem, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            for (final l in letters)
              _OptionTile(
                letter: l,
                text: q.options[l] ?? '',
                state: !result
                    ? _OptState.normal
                    : l == q.answer
                        ? _OptState.correct
                        : (l == selected ? _OptState.wrong : _OptState.normal),
                onTap: result ? null : () => onChoose(l),
              ),
          ],
        ),
      ),
    );
  }
}

enum _OptState { normal, correct, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.letter, required this.text, required this.state, this.onTap});
  final String letter;
  final String text;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (border, bg, icon, color) = switch (state) {
      _OptState.correct => (theme.colorScheme.primary, theme.colorScheme.primaryContainer, Icons.check_circle, Colors.green.shade700),
      _OptState.wrong => (theme.colorScheme.error, theme.colorScheme.errorContainer, Icons.cancel, theme.colorScheme.error),
      _OptState.normal => (theme.colorScheme.outlineVariant, null, null, null),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: border, width: state == _OptState.normal ? 1 : 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(radius: 14, child: Text(letter, style: const TextStyle(fontSize: 13))),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
              if (icon != null) ...[const SizedBox(width: 6), Icon(icon, color: color, size: 22)],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.correct, required this.answer});
  final bool correct;
  final String answer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: correct ? theme.colorScheme.primaryContainer : theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(correct ? Icons.check_circle : Icons.cancel,
              color: correct ? Colors.green.shade700 : theme.colorScheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              correct ? 'Doğru! 🎉' : 'Yanlış. Doğru cevap: $answer şıkkı.',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}
