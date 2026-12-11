import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../audio/stt_service.dart';
import '../audio/barge_in.dart';
import '../audio/interrupt.dart';
import '../core/edition.dart';
import '../core/turkish_text.dart' show forSpeech;
import '../rag/answerer.dart';
import '../rag/cloud_answerer.dart';
import '../rag/cloud_engines.dart';
import '../rag/conversation.dart';
import '../rag/exam_domain.dart';
import '../rag/exam_methods.dart';
import '../rag/index_store.dart';
import '../rag/llm_engine.dart';
import '../rag/mistakes.dart';
import '../rag/question_parser.dart';
import '../rag/solver.dart';
import '../rag/sure_vote.dart';
import 'camera_screen.dart';
import 'main_shell.dart' show MainShell;
import 'widgets.dart';
import 'shell_nav.dart';

enum _Phase { idle, listening, decoding, thinking }

class _Exchange {
  _Exchange(this.question, this.parsed);
  final String question;
  final ParsedQuestion parsed;
  Answer? answer;
  bool done = false;

  /// Kullanıcının geri bildirimi: true = doğru, false = düzeltildi.
  bool? feedback;
}

/// Asistanla sohbet: sesli, yazılı veya kameradan okunan soru; cevap
/// belgelere dayanır, yapay zeka açıklar ve cümle cümle sesli okunur.
/// Sohbet modunda cevap bitince asistan kendiliğinden yeniden dinler.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _level = ValueNotifier<double>(0);
  final List<_Exchange> _items = [];
  _Phase _phase = _Phase.idle;
  bool _alive = true;

  // Söz kesme: asistan konuşurken kullanıcı araya girerse okuma bekletilir.
  BargeInMonitor? _barge;
  bool _bargeBusy = false;
  _Phase _phaseBeforeBarge = _Phase.idle;
  int _askToken = 0;

  AppServices get s => widget.services;
  bool get _conversation => s.settings.conversationMode;

  @override
  void initState() {
    super.initState();
    _warmUp();
    s.tts?.speaking.addListener(_onSpeakingChanged);
  }

  bool get _bargeEnabled => _conversation && s.settings.bargeIn && s.stt != null && s.tts != null;

  /// Asistan konuşmaya başlayınca mikrofon "söz kesme" için dinlenir.
  void _onSpeakingChanged() {
    final speaking = s.tts?.speaking.value ?? false;
    if (speaking) {
      if (_bargeEnabled && !_bargeBusy && _phase != _Phase.listening && _phase != _Phase.decoding) {
        unawaited(_watchBargeIn());
      }
    } else if (!_bargeBusy) {
      unawaited(_barge?.stop());
    }
  }

  Future<void> _watchBargeIn() async {
    if (_barge?.running ?? false) return;
    final mic = await s.resolveMic();
    final b = _barge ??= BargeInMonitor(device: mic?.device);
    final path = await b.watch(onSpeechStart: () {
      _bargeBusy = true;
      _phaseBeforeBarge = _phase;
      unawaited(s.tts?.hold());
      if (mounted) setState(() => _phase = _Phase.listening);
    });
    if (!_bargeBusy) return; // kimse konuşmadı, okuma kendiliğinden bitti
    if (path == null) {
      await _handleInterrupt(''); // çok kısa ses: gürültü
      return;
    }
    if (mounted) setState(() => _phase = _Phase.decoding);
    final r = await s.stt!.recognizeWav(path);
    await _handleInterrupt(r.outcome == SttOutcome.text ? r.text : '');
  }

  /// Araya girilince söylenene göre: devam et / dur / yeni soru.
  Future<void> _handleInterrupt(String text) async {
    final tts = s.tts;
    _bargeBusy = false;
    if (tts == null || !mounted) return;
    final intent = classifyInterrupt(text);
    final echo = text.isNotEmpty && looksLikeEcho(text, tts.heldSentences.take(2).toList());
    if (intent == InterruptIntent.bos || echo || intent == InterruptIntent.devam) {
      setState(() => _phase = _phaseBeforeBarge);
      tts.resumeHeld();
      if (_phase == _Phase.idle) unawaited(_afterSpeechListen());
      return;
    }
    if (intent == InterruptIntent.dur) {
      setState(() => _phase = _phaseBeforeBarge);
      _snack('Durdum. "Kaldığın yerden devam et" dersen sürdürürüm.');
      return; // okuma bekletilmiş olarak kalır
    }
    // Yeni bir soru ya da söz: eski okuma bırakılır, yenisi cevaplanır.
    tts.dropHeld();
    _cancelAll();
    setState(() => _phase = _Phase.idle);
    _text.text = text;
    await _ask(text, fromVoice: true);
  }

  /// Sohbet modu: okuma bitince kullanıcıyı yeniden dinle.
  Future<void> _afterSpeechListen() async {
    final tts = s.tts;
    if (tts == null) return;
    final ticket = ++_autoListenTicket; // yalnızca en son istek dinlemeyi başlatır
    await tts.whenIdle();
    if (ticket != _autoListenTicket) return;
    if (!_alive || !mounted || !_conversation || tts.isHeld || _bargeBusy || _phase != _Phase.idle) return;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (ticket != _autoListenTicket) return;
    if (_alive && mounted && _phase == _Phase.idle && !tts.isHeld && !_bargeBusy) await _listen(auto: true);
  }

  int _autoListenTicket = 0;

  /// Modeller ekran açılınca arka planda yüklenir; ilk cevap hızlanır. Bu ekran Sınav bölümünde kamerayla birlikte programın
  /// açılışında kurulur: büyük dil modeli ve anlam modeli ancak "Soru Çöz" sekmesi gerçekten açılınca yüklenir (kamera o sırada
  /// kapalıdır). Açılışta yüklenince kamera ile 2,6 GB'lık model aynı anda bellekte durur ve Android programı kapatabilir.
  Future<void> _warmUp() async {
    try {
      await s.tts?.warmUp();
      await s.stt?.warmUp();
    } catch (e) {
      _snack('Model yüklenemedi: ${friendlyError(e)}');
    }
    MainShell.active.addListener(_onSection);
    _onSection();
  }

  void _onSection() {
    if (!_alive || MainShell.active.value != 'ask') return;
    unawaited(_warmHeavy());
  }

  Future<void> _warmHeavy() async {
    try {
      // Az RAM'li telefonda dil modeli ilk soruda yüklenir (bellek dolmasın).
      if (s.settings.aiAnswers && !s.profile.lowMemory) await s.llm?.warmUp();
      if (!_alive || MainShell.active.value != 'ask') {
        // Yüklenirken Sınav'a geçildiyse model kamerayla birlikte bellekte kalmasın
        if (MainShell.active.value == 'sinav') await s.freeForCamera();
        return;
      }
      await s.semanticEmbedder?.warmUp();
    } catch (e) {
      _snack('Model yüklenemedi: ${friendlyError(e)}');
    }
  }

  @override
  void dispose() {
    _alive = false;
    MainShell.active.removeListener(_onSection);
    s.tts?.speaking.removeListener(_onSpeakingChanged);
    unawaited(_barge?.dispose());
    s.answerer.cancel();
    s.solver.cancel();
    s.stopSpeaking();
    s.stt?.stopListening();
    _text.dispose();
    _scroll.dispose();
    _level.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ sesli soru

  Future<void> _listen({bool auto = false}) async {
    final stt = s.stt;
    if (stt == null) {
      _snack(s.modelProblem ?? 'Sesli soru için model paketi gerekli (Ayarlar > Model paketi).');
      return;
    }
    if (_micOpen) return; // zaten dinleniyor
    _micOpen = true;
    try {
      await _listenInner(stt, auto: auto);
    } finally {
      _micOpen = false;
    }
  }

  bool _micOpen = false;

  Future<void> _listenInner(SttService stt, {required bool auto}) async {
    // Okuma "dur" ile bekletildiyse korunur: kullanıcı "devam et" diyebilir.
    if (!(s.tts?.isHeld ?? false)) {
      await s.stopSpeaking();
      _cancelAll();
    }
    await _barge?.stop();
    final mic = await s.resolveMic();
    if (!auto && s.settings.micId != null && mic == null) {
      _snack('Seçili mikrofon (${s.settings.micLabel}) takılı değil; telefonun mikrofonu kullanılıyor.');
    }
    if (!mounted) return;
    setState(() => _phase = _Phase.listening);
    final result = await stt.listenOnce(
      device: mic?.device,
      onLevel: (v) => _level.value = v,
      onDecoding: () {
        if (mounted) setState(() => _phase = _Phase.decoding);
      },
    );
    _level.value = 0;
    if (!mounted) return;
    setState(() => _phase = _Phase.idle);
    switch (result.outcome) {
      case SttOutcome.text:
        _text.text = result.text; // yanlış duyulduysa düzeltip tekrar gönderebilsin
        await _ask(result.text, fromVoice: true);
      case SttOutcome.noSpeech:
        if (auto) {
          _snack('Ses gelmedi; sohbet modu dinlemeyi durdurdu. Devam etmek için mikrofona dokun.');
        } else {
          _snack('Ses algılanamadı. Mikrofona biraz daha yakın ve net konuş.');
        }
      case SttOutcome.error:
        _snack(result.text);
    }
  }

  // ------------------------------------------------------------ cevap

  List<ChatTurn> _history() {
    final done = _items.where((e) => e.done && e.answer != null).toList();
    final last = done.length > 2 ? done.sublist(done.length - 2) : done;
    return [
      for (final e in last) ...[
        ChatTurn(TurnRole.user, e.question),
        ChatTurn(TurnRole.assistant, _short(e.answer!.displayText)),
      ],
    ];
  }

  static String _short(String s) => s.length > 400 ? '${s.substring(0, 400)}…' : s;

  void _cancelAll() {
    s.answerer.cancel();
    _voter?.stop();
    s.solver.cancel();
  }

  /// "Yalnız emin olduklarını cevapla": süren yeniden çözümler.
  SureVoter? _voter;

  Future<void> _ask(String question, {bool fromVoice = false, Uint8List? image}) async {
    final q = question.trim();
    if (q.isEmpty) return;
    // Bekletilen okuma varken "devam et" / "dur" komutları.
    final held = s.tts;
    if (held != null && held.isHeld) {
      final intent = classifyInterrupt(q);
      if (intent == InterruptIntent.devam) {
        held.resumeHeld();
        if (fromVoice) unawaited(_afterSpeechListen());
        return;
      }
      if (intent == InterruptIntent.dur || intent == InterruptIntent.bos) return;
    }
    if (_phase == _Phase.thinking) return;
    final token = ++_askToken;
    await s.stopSpeaking();
    _cancelAll();
    // Test sorusu mu (şıklı, öncüllü, doğru/yanlış)? Öyleyse çözücüye gider.
    final parsed = parseQuestion(q);
    final ai = s.aiReady && s.settings.aiAnswers;
    final canGeneral = ai && (s.settings.generalKnowledge || parsed.isSolvable);
    final chatty = clockAnswer(q, DateTime.now()) != null || isSmallTalk(q);
    // Ayarlar'da Sınav için işaretli firmalar/modeller (yoksa eski yol: Modal RAG / telefon). "Yalnız yerel model" seçiliyse
    // öteki modeller ve Modal hiç sorulmaz: telefondaki yol (kitaplar ve telefondaki model) kullanılır.
    final onlyLocal = s.localMode == 'only';
    final models = chatty || onlyLocal ? const <AiModel>[] : s.activeModels(AiScope.sinav);
    final cloudReady = s.cloudReady && !onlyLocal;
    if (models.isEmpty && !cloudReady && s.index.isEmpty && s.libraries.isEmpty && !canGeneral && !chatty) {
      _snack(kEgitim
          ? 'Cevap verecek kaynak yok: Ayarlar > Yapay zeka firmaları bölümünde ${kSinav ? 'Sınav' : 'Asistan'} için bir model '
              'işaretle ya da Kitaplarım\'dan kitap ekle.'
          : 'Cevap verecek kaynak yok: Ayarlar > Yapay zeka firmaları bölümünde Sınav için bir model işaretle ya da '
              'Ayarlar > Kütüphaneler\'den hazır kütüphane kur.');
      return;
    }
    final previous = _items.where((e) => e.done).map((e) => e.question).lastOrNull;
    final history = _history();
    final ex = _Exchange(q, parsed);
    if (!fromVoice) _text.clear(); // yazılan soru gönderildi
    setState(() {
      _items.add(ex);
      _phase = _Phase.thinking;
    });
    _scrollToEnd();

    final tts = s.tts;
    final mode = s.settings.interactionMode;
    // Sesli ve görüntülü modda cevap her zaman sesli okunur; hibritte ayar belirler.
    final speaker = (mode == 'hibrit' ? s.settings.autoSpeak : true) ? tts : null;
    // Durdurulan ya da yerine yeni soru sorulan bir cevabın geç gelen cümleleri okunmaz.
    final void Function(String sentence)? speak = speaker == null
        ? null
        : (t) {
            if (token == _askToken) speaker.enqueue(t);
          };
    _active = ex;
    void onUpdate(Answer partial) {
      if (!mounted) return;
      setState(() => ex.answer = partial);
      _scrollToEnd();
    }

    try {
      // İnternet varken güçlü bulut beynine (Modal RAG) git; sohbet/saat
      // cümlelerinde ve ağ/sunucu hatasında cihaz-içi (offline) cevaba düş.
      Answer a;
      Future<Answer> fallback() async {
        if (cloudReady && !chatty) {
          try {
            return await s.cloudAnswerer.answer(q, history: history, onSpeak: speak);
          } catch (_) {}
        }
        return _localAnswer(q, parsed, history, previous, onUpdate, speak);
      }

      if (models.isNotEmpty) {
        // İşaretli modellere aynı anda sor; ilk gelen okunur, üst sıradaki gelince güncellenir.
        try {
          a = await _raceAnswer(q, image, models, history, ex, token, speak);
        } catch (e) {
          if (token != _askToken) return; // durduruldu ya da yeni soru soruldu
          _snack('Seçili modeller cevap veremedi (${friendlyError(e)}); yedek yola geçiliyor.');
          a = await fallback();
        }
      } else {
        a = await fallback();
      }
      if (!mounted) return;
      if (identical(_active, ex)) _active = null;
      setState(() {
        // Durdurulduysa ya da bu arada yeni soru sorulduysa geç gelen cevap yalnız kendi kartını
        // tamamlar; ekranın durumuna dokunmaz.
        ex.answer = a;
        ex.done = true;
        if (token == _askToken) {
          if (_bargeBusy) {
            _phaseBeforeBarge = _Phase.idle;
          } else {
            _phase = _Phase.idle;
          }
        }
      });
      _scrollToEnd();
    } catch (e) {
      if (identical(_active, ex)) _active = null;
      if (token != _askToken) return; // durduruldu
      if (mounted && !_bargeBusy) setState(() => _phase = _Phase.idle);
      _snack('Cevap üretilemedi: ${friendlyError(e)}');
      return;
    }

    // Sohbet modu: cevap okununca kendiliğinden yeniden dinle.
    if (fromVoice && _conversation && tts != null && token == _askToken) await _afterSpeechListen();
  }

  /// Sınav: Ayarlar'da işaretli modellere soruyu (ve varsa kamera karesini) aynı
  /// anda yollar. İlk cevap hemen gösterilir ve okunur; üstünlük sırası daha
  /// yüksek model sonradan cevap verirse (ayara göre) kart onunla değişir.
  Future<Answer> _raceAnswer(
    String q,
    Uint8List? image,
    List<AiModel> models,
    List<ChatTurn> history,
    _Exchange ex,
    int token,
    void Function(String sentence)? onSpeak,
  ) async {
    // Yazılı/sesli ek sorularda ("neden?", "B neden olmaz?") önceki konuşma da gider.
    final earlier = image != null || history.isEmpty
        ? ''
        : 'Önceki konuşma (yeni soru buna bağlı olabilir):\n${[
            for (final t in history) '${t.role == TurnRole.user ? 'Kullanıcı' : 'Asistan'}: ${t.text}',
          ].join('\n')}\n\nYeni soru: ';
    final text = image == null ? '$earlier$q' : 'Soru sayfasının fotoğrafı ektedir. OCR metni (hatalı olabilir):\n$q';
    Answer card(RaceAnswer r, {required bool first}) => cloudTextAnswer(
          r.text,
          note: first ? 'Cevaplayan: ${r.model.label}' : 'Üst sıradaki ${r.model.label} ile güncellendi',
        );
    Answer? shown;
    // Yerel model listede "ilk sırada" ya da "son sırada" ise soruya o da katılır (yazılı soruyu ya da fotoğrafın okunan yazısını çözer);
    // "yalnız ötekilere ulaşılamazsa" yerinde yedek yol (telefondaki model) zaten kullanılır.
    final localMode = s.localMode;
    final withLocal = (localMode == 'first' || localMode == 'last') && q.trim().isNotEmpty;
    final winner = await s.solveSinav(
      (m) => s.askModel(m, system: sinavSystem, text: text, jpeg: image),
      localText: withLocal ? () async => q : null,
      cancelled: () => token != _askToken,
      onAnswer: (r, {required bool first, required bool speak}) {
        if (!mounted || token != _askToken) return;
        final base = card(r, first: first);
        final a = r.notes.isEmpty ? base : cloudTextAnswer(r.text, note: '${base.note ?? ''} · ${r.notes.join(' ')}');
        shown = a;
        setState(() {
          ex.answer = a;
          // İlk cevap geldi: ekran serbest kalır (üst sıradaki model arka planda beklenir).
          ex.done = true;
          if (_bargeBusy) {
            _phaseBeforeBarge = _Phase.idle;
          } else if (_phase == _Phase.thinking) {
            _phase = _Phase.idle;
          }
        });
        _scrollToEnd();
        if (!speak || onSpeak == null) return;
        // Kullanıcı bu arada konuşmaya başladıysa güncellenen cevap sesli okunmaz (ekranda görünür).
        if (!first && _phase != _Phase.idle) return;
        if (first) {
          onSpeak(a.speechText);
        } else {
          // Önceki cevabın okunması kesilir, yenisi okunur.
          unawaited(s.stopSpeaking().then((_) => onSpeak(a.speechText)));
        }
      },
    );
    final last = shown;
    if (last == null) return card(winner, first: true);
    // "Son sırada": yerel modelin cevabı ötekilerden sonra geldi; farkı karta not olarak eklenir
    final extra = [for (final n in winner.notes) if (!(last.note ?? '').contains(n)) n];
    if (extra.isEmpty || token != _askToken) return last;
    final a = cloudTextAnswer(winner.text, note: '${last.note ?? ''} · ${extra.join(' ')}');
    if (mounted) setState(() => ex.answer = a);
    if (winner.localSay.isNotEmpty) onSpeak?.call(winner.localSay);
    return a;
  }

  /// Cevabı beklenen soru kartı (yoksa null).
  _Exchange? _active;

  /// "Durdur": süren cevap üretimini bırakır ve ekranı serbest bırakır. Telefondaki model
  /// hemen durur; internete gitmiş istekler beklenmez, geç gelen cevapları okunmaz.
  void _stopThinking() {
    _cancelAll();
    s.stopSpeaking();
    final ex = _active;
    _active = null;
    _askToken++;
    setState(() {
      if (ex != null && ex.answer == null) {
        ex.answer = cloudTextAnswer('Durduruldu.', label: 'Durduruldu');
        ex.done = true;
      }
      _phase = _Phase.idle;
    });
  }

  /// Cihaz-içi (offline) cevap: test sorusu çözücü ya da belge cevaplayıcı.
  Future<Answer> _localAnswer(
    String q,
    ParsedQuestion parsed,
    List<ChatTurn> history,
    String? previous,
    void Function(Answer partial) onUpdate,
    void Function(String sentence)? onSpeak,
  ) {
    if (parsed.isSolvable && s.settings.localSureOnly && s.settings.aiAnswers && parsed.kind != QuestionKind.dogruYanlis &&
        parsed.options.length >= 2) {
      return _sureAnswer(parsed, onUpdate, onSpeak);
    }
    return parsed.isSolvable
        ? s.solver.solve(
            parsed,
            useAi: s.settings.aiAnswers,
            deepThinking: s.settings.deepThinking,
            onUpdate: onUpdate,
            onSpeak: onSpeak,
          )
        : s.answerer.answer(
            q,
            history: history,
            previousQuestion: previous,
            length: s.settings.answerLength,
            useAi: s.settings.aiAnswers,
            generalKnowledge: s.settings.generalKnowledge,
            onUpdate: onUpdate,
            onSpeak: onSpeak,
          );
  }

  /// "Yalnız emin olduklarını cevapla" (yerel yapay zeka): soru önce asıl sırasıyla çözülür, sonra şıklar kaydırılarak ayardaki
  /// sayıya tamamlanır. Yeterince çözümde aynı şık çıkmazsa cevap verilmez ("Emin değilim"); asıl çözüm azınlıkta kaldıysa
  /// çoğunluğun şıkkı verilir.
  Future<Answer> _sureAnswer(ParsedQuestion parsed, void Function(Answer partial) onUpdate, void Function(String sentence)? onSpeak) async {
    final first = await s.solver.solve(parsed, useAi: true, deepThinking: s.settings.deepThinking, onUpdate: onUpdate);
    final sol = first.solution;
    if (sol == null || sol.answer == null || !sol.byAi || sol.fromNotes) {
      onSpeak?.call(first.speechText);
      return first;
    }
    final runs = s.settings.localSureRuns, agree = s.settings.localSureAgree;
    final voter = SureVoter(s.solver);
    _voter = voter;
    final letters = await voter.letters(parsed, runs, first: sol.answer, deep: s.settings.deepThinking,
        onProgress: (done, n) => onUpdate(first.copyWith(generating: true, note: 'Emin olmak için yeniden çözülüyor ($done/$n)…')));
    if (identical(_voter, voter)) _voter = null;
    final v = tally(letters);
    if (letters.length < runs) return first.copyWith(generating: false); // durduruldu
    if (v.sure(agree) && v.top == sol.answer) {
      final a = first.copyWith(generating: false, note: sureConfirmed(v));
      onSpeak?.call(a.speechText);
      return a;
    }
    if (v.sure(agree)) {
      final a = Answer(
        mode: AnswerMode.cozum,
        solution: Solution(question: parsed, answer: v.top, byAi: true),
        note: 'İlk çözümde ${sol.answer} çıktı ama ${v.runs} çözümün ${v.agree} tanesinde ${v.top} çıktı; cevap ${v.top}.',
      );
      onSpeak?.call(forSpeech('${a.note}'));
      return a;
    }
    final a = Answer(mode: AnswerMode.cozum, label: 'Emin değilim', note: sureNote(v), lowConfidence: true);
    onSpeak?.call(forSpeech(sureNote(v)));
    return a;
  }

  /// Kameradan en son sorulan sorunun metni (seri okumada aynı sayfa yeniden sorulmaz).
  String _lastCameraText = '';

  /// Seri okumada cevabın okunmasını bekler: 2 saniye boyunca ne düşünme ne konuşma varsa biter.
  Future<void> _waitAnswerSpoken() async {
    var quiet = 0;
    for (var i = 0; i < 600 && mounted; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final speaking = s.tts?.speaking.value ?? false;
      quiet = (speaking || _phase == _Phase.thinking) ? 0 : quiet + 1;
      if (quiet >= 4) return;
    }
  }

  Future<void> _fromCamera({bool chained = false}) async {
    if (!chained) await s.stopSpeaking();
    if (!mounted) return;
    final ocrText = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(builder: (_) => CameraScreen(services: s, previous: chained ? _lastCameraText : '')),
    );
    if (ocrText == null) {
      s.lastCapture = null;
      return;
    }
    // Sınav için işaretli model varsa kare görüntü olarak da gider (modelin kendisi okur).
    final image = s.activeModels(AiScope.sinav).isEmpty ? null : s.lastCapture;
    s.lastCapture = null;
    if (ocrText.trim().isEmpty && image == null) return;
    // Uzun OCR metninin ilk kısmı yeterli (şıklarıyla birlikte bir soru); görüntü varsa tamamı gider.
    final limit = image == null ? 1500 : 6000;
    var q = ocrText.length > limit ? ocrText.substring(0, limit) : ocrText;
    if (q.trim().isEmpty) q = 'Kameradan okunan soru';
    _text.text = q;
    _lastCameraText = ocrText;
    await _ask(q, image: image);
    // Seri okuma: cevap okununca kamera kendiliğinden yeniden açılır; kullanıcı kameradan
    // geri dönünce (ocrText == null) seri biter.
    if (!mounted || !s.settings.serialCamera) return;
    await _waitAnswerSpoken();
    if (!mounted || !s.settings.serialCamera) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    await _fromCamera(chained: true);
  }

  // ------------------------------------------------------------ geri bildirim (öğrenme)

  Future<void> _confirm(_Exchange e) async {
    final sol = e.answer?.solution;
    setState(() => e.feedback = true);
    if (sol == null || sol.fromNotes || sol.answer == null) {
      _snack('Teşekkürler!');
      return;
    }
    try {
      await s.ingestor.teach(
        text: QuestionSolver.noteFor(e.parsed, sol.answer!, explanation: sol.explanation),
        heading: 'Onaylanan çözüm',
      );
      _snack('Teşekkürler, bu çözümü hatırlayacağım.');
    } catch (_) {}
  }

  Future<void> _correct(_Exchange e) async {
    final p = e.parsed;
    final result = await showDialog<({String? letter, String text})>(
      context: context,
      builder: (_) => _CorrectionDialog(parsed: p, current: e.answer?.solution?.answer),
    );
    if (result == null) return;
    try {
      if (result.letter != null) {
        final letter = result.letter!;
        final given = e.answer?.solution?.answer;
        final wrong = given != null && given != letter ? given : null;
        final type = p.options.isEmpty ? null : examType(p, detectDomain(p));
        // Nedeni yazılmadıysa asistan doğru cevabın nedenini kendisi çıkarır (sayısalda
        // doğru cevaba götüren denklem kodla doğrulanır); hata defterine bu yazılır.
        var why = result.text.trim();
        if (why.isEmpty && s.solver.llm != null && s.settings.aiAnswers) {
          why = await _withProgress('Doğru cevabın nedenini çıkarıyorum…',
                  s.solver.explainAnswer(p, letter, wrong: wrong)) ??
              '';
        }
        final c = QuestionSolver.conceptFor(p, letter);
        await s.ingestor.teach(
          text: QuestionSolver.noteFor(p, letter, explanation: why),
          heading: mistakeHeading(type, wrong),
          term: c?.term,
          definition: c?.definition,
        );
        final fixed = s.solver.taughtSolution(p);
        setState(() {
          e.feedback = false;
          if (fixed != null) {
            e.answer = Answer(
              mode: AnswerMode.cozum,
              solution: fixed,
              sources: e.answer?.sources ?? const [],
              note: 'Düzelttiğin cevap. Hata defterine yazdım: bu soru tekrar sorulursa böyle cevaplayacağım, '
                  '${type == null ? 'benzer sorularda da bu bilgiyi önce kullanacağım' : 'aynı türden sorularda bu hatayı yapmamak için bu dersi kullanacağım'}.',
            );
          }
        });
        final speech = fixed?.speechText;
        if (speech != null && s.settings.autoSpeak) s.tts?.enqueue(speech);
      } else if (result.text.trim().length >= 5) {
        await s.ingestor.teach(text: 'Soru: ${p.stem} Doğrusu: ${result.text.trim()}', heading: 'Düzeltme');
        setState(() => e.feedback = false);
      }
      _snack('Öğrendim. Benzer sorularda bu bilgiyi önce kullanacağım.');
    } catch (err) {
      _snack('Kaydedilemedi: ${friendlyError(err)}');
    }
  }

  /// Uzun süren işlem sırasında küçük bir bekleme penceresi.
  Future<T?> _withProgress<T>(String message, Future<T?> work) async {
    if (!mounted) return work;
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 16),
          Expanded(child: Text(message)),
        ]),
      ),
    ));
    try {
      return await work;
    } catch (_) {
      return null;
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _readAloud(String text) async {
    final tts = s.tts;
    if (tts == null) return;
    await tts.speak(text);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  // ------------------------------------------------------------ arayüz

  @override
  Widget build(BuildContext context) {
    final busy = _phase != _Phase.idle;
    final tts = s.tts;
    final mode = s.settings.interactionMode; // sesli | goruntulu | hibrit
    return Scaffold(
      appBar: AppBar(
        leading: ShellNav.leadingOf(context),
        title: const Text(kSinav ? 'Soru Çöz' : 'Asistan'),
        actions: [
          IconButton(
            tooltip: _conversation ? 'Sohbet modu açık' : 'Sohbet modu kapalı',
            isSelected: _conversation,
            icon: const Icon(Icons.forum_outlined),
            selectedIcon: const Icon(Icons.forum),
            onPressed: () async {
              await s.settings.setConversationMode(!_conversation);
              if (!mounted) return;
              setState(() {});
              _snack(_conversation
                  ? 'Sohbet modu açık: cevap okununca asistan seni yeniden dinler.'
                  : 'Sohbet modu kapalı.');
            },
          ),
          IconButton(
            tooltip: 'Kameradan oku',
            icon: const Icon(Icons.photo_camera_outlined),
            onPressed: busy ? null : _fromCamera,
          ),
          if (tts != null)
            ValueListenableBuilder<bool>(
              valueListenable: tts.speaking,
              builder: (context, speaking, child) => IconButton(
                tooltip: 'Sesi durdur',
                icon: const Icon(Icons.stop_circle_outlined),
                onPressed: speaking ? s.stopSpeaking : null,
              ),
            ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          if (_items.isEmpty && !busy)
            _Intro(
              services: s,
              onExample: (t) => setState(() => _text.text = t),
              onListen: s.speechReady ? _listen : null,
              onCamera: _fromCamera,
            ),
          for (final e in _items) ...[
            _QuestionBubble(text: e.question),
            if (e.answer != null)
              _AnswerCard(
                answer: e.answer!,
                onRead: s.tts == null ? null : _readAloud,
                feedback: e.feedback,
                onConfirm: e.done && e.answer!.mode == AnswerMode.cozum ? () => _confirm(e) : null,
                onCorrect: e.done && e.answer!.mode == AnswerMode.cozum ? () => _correct(e) : null,
              )
            else
              const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: LinearProgressIndicator()),
            const SizedBox(height: 12),
          ],
          if (_phase == _Phase.listening) _ListeningCard(level: _level, auto: _conversation),
          if (_phase == _Phase.decoding)
            const _StatusCard(icon: Icons.graphic_eq, text: 'Söylediğin metne çevriliyor…'),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 12, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  enabled: !busy,
                  textInputAction: TextInputAction.send,
                  minLines: 1,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText: 'Yazarak sor…',
                    suffixIcon: IconButton(
                      tooltip: 'Gönder',
                      icon: const Icon(Icons.send),
                      onPressed: busy ? null : () => _ask(_text.text),
                    ),
                  ),
                  onSubmitted: (v) => _ask(v),
                ),
              ),
              const SizedBox(width: 12),
              // Görüntülü kullanımda büyük düğme kameradır; cevap beklenirken "durdur" olur.
              if (mode == 'goruntulu' && _phase != _Phase.thinking)
                FloatingActionButton(
                  heroTag: null, // sekmeler aynı sayfada (IndexedStack): yüzen düğmeler uçuş canlandırması paylaşmasın
                  tooltip: 'Kameradan oku',
                  onPressed: busy ? null : _fromCamera,
                  child: const Icon(Icons.photo_camera),
                )
              else
                FloatingActionButton(
                  heroTag: null,
                  tooltip: switch (_phase) {
                    _Phase.listening => 'Dinlemeyi bitir',
                    _Phase.thinking => 'Durdur',
                    _ => 'Sesli sor',
                  },
                  onPressed: switch (_phase) {
                    _Phase.listening => () => _bargeBusy ? _barge?.finishNow() : s.stt?.stopListening(),
                    _Phase.idle => _listen,
                    _Phase.thinking => _stopThinking,
                    _Phase.decoding => null,
                  },
                  child: Icon(switch (_phase) {
                    _Phase.listening => Icons.stop,
                    _Phase.idle => s.speechReady ? Icons.mic : Icons.mic_off,
                    _Phase.thinking => Icons.stop_circle_outlined,
                    _Phase.decoding => Icons.hourglass_top,
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.services, required this.onExample, this.onListen, this.onCamera});
  final AppServices services;
  final void Function(String text) onExample;
  final VoidCallback? onListen;
  final VoidCallback? onCamera;

  @override
  Widget build(BuildContext context) {
    final s = services;
    final theme = Theme.of(context);
    final books = s.index.listDocuments().where((d) => d.status == 'ready' && d.path != IndexStore.notesPath).length;
    final chips = <(IconData, String, bool)>[
      (Icons.auto_awesome, s.aiReady ? 'Yapay zeka: ${s.llm!.name}' : 'Yapay zeka kurulu değil', s.aiReady),
      (Icons.record_voice_over_outlined, s.speechReady ? 'Sesli konuşma hazır' : 'Ses kurulu değil', s.speechReady),
      (Icons.library_books_outlined, '$books kitap', books > 0),
      if (s.libraries.any(s.libraryEnabled))
        (Icons.local_library_outlined, s.libraries.where(s.libraryEnabled).map((l) => l.short).join(' · '), true),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Merhaba!', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Kitaplarından öğrendiklerimle sorularını cevaplar, test sorularını şık şık çözerim.',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (icon, label, ok) in chips)
              Chip(
                avatar: Icon(icon, size: 18, color: ok ? theme.colorScheme.primary : theme.colorScheme.error),
                label: Text(label),
                visualDensity: VisualDensity.compact,
              ),
          ]),
          const SizedBox(height: 20),
          Text('Neler yapabilirim?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _Suggestion(
            icon: Icons.mic_none,
            title: 'Sesli sor',
            text: 'Mikrofona dokun ve sorunu söyle; sustuğunda dinleme biter. Sağ üstteki sohbet simgesiyle '
                'elleri serbest konuşabilir, konuşurken sözümü kesebilirsin.',
            onTap: onListen,
          ),
          _Suggestion(
            icon: Icons.quiz_outlined,
            title: 'Test sorusu çöz',
            text: 'Soruyu şıklarıyla yaz ya da söyle ("a şıkkı …, be şıkkı …"). Her şıkkı tek tek değerlendiririm.',
            onTap: () => onExample('Aşağıdakilerden hangisi …?\nA) \nB) \nC) \nD) \nE) '),
          ),
          _Suggestion(
            icon: Icons.photo_camera_outlined,
            title: 'Kameradan okut',
            text: 'Kitaptaki soruyu kameraya göster; okuyup çözerim.',
            onTap: onCamera,
          ),
          _Suggestion(
            icon: Icons.menu_book_outlined,
            title: 'Kitaptan sor',
            text: 'Örneğin: "Edebiyat-ı Cedide nedir?" Cevabın altında kaynak kitap ve sayfa yazar.',
            onTap: () => onExample('Edebiyat-ı Cedide nedir?'),
          ),
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.icon, required this.title, required this.text, this.onTap});
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: IconBadge(icon: icon),
          title: Text(title, style: theme.textTheme.titleMedium),
          subtitle: Text(text),
          trailing: onTap == null ? null : Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _QuestionBubble extends StatelessWidget {
  const _QuestionBubble({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(left: 48, bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(text, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onPrimary)),
      ),
    );
  }
}

class _ListeningCard extends StatelessWidget {
  const _ListeningCard({required this.level, required this.auto});
  final ValueNotifier<double> level;
  final bool auto;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.hearing),
              const SizedBox(width: 12),
              Expanded(
                child: Text(auto
                    ? 'Dinliyorum (sohbet modu)… Sustuğunda kendiliğinden biter.'
                    : 'Dinliyorum… Sustuğunda kendiliğinden biter.'),
              ),
            ]),
            const SizedBox(height: 12),
            ValueListenableBuilder<double>(
              valueListenable: level,
              builder: (context, v, child) => LinearProgressIndicator(value: v),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(text),
          trailing: const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer, this.onRead, this.feedback, this.onConfirm, this.onCorrect});
  final Answer answer;
  final Future<void> Function(String text)? onRead;
  final bool? feedback;
  final VoidCallback? onConfirm;
  final VoidCallback? onCorrect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = answer;
    final lib = a.sources.isEmpty ? '' : a.sources.first.chunk.library;
    final modeLabel = a.label ?? switch (a.mode) {
      AnswerMode.alinti => lib.isEmpty ? 'Belgeden alıntı' : 'Alıntı · $lib',
      AnswerMode.uretken => lib.isEmpty ? 'Yapay zeka · belgeye dayalı' : 'Yapay zeka · $lib kaynaklı',
      AnswerMode.genel => 'Genel bilgi · kitaplarında yok',
      AnswerMode.sohbet => 'Sohbet',
      AnswerMode.bulunamadi => 'Belgelerde yok',
      AnswerMode.cozum => switch (a.solution) {
          final x? when x.fromNotes => 'Soru çözümü · öğrettiğin cevap',
          final x? when x.byAi && x.question.options.isNotEmpty =>
            'Soru çözümü · ${examTypeLabel(examType(x.question, detectDomain(x.question)))}',
          final x? when x.byAi => 'Soru çözümü · yapay zeka',
          _ => 'Soru çözümü · kitaptan tahmin',
        },
    };
    final sol = a.solution;
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
      fontStyle: FontStyle.italic,
    );
    final hasAiText = a.sentences.isNotEmpty;
    final anyUnverified = a.sentences.any((s) => !s.verified);

    return Card(
      margin: const EdgeInsets.only(right: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Chip(label: Text(modeLabel), visualDensity: VisualDensity.compact),
              if (a.lowConfidence && (a.mode == AnswerMode.alinti || a.mode == AnswerMode.cozum) && !a.generating)
                const Chip(label: Text('Düşük güven: kontrol et'), visualDensity: VisualDensity.compact),
              if (sol != null && sol.question.negative)
                const Chip(label: Text('Olumsuz soru'), visualDensity: VisualDensity.compact),
              if (onRead != null && !a.generating)
                IconButton(
                  tooltip: 'Cevabı sesli oku',
                  icon: const Icon(Icons.volume_up_outlined),
                  onPressed: () => onRead!(a.speechText),
                ),
            ]),
            if (a.searchedFor != null) ...[
              const SizedBox(height: 4),
              Text('Aranan: ${a.searchedFor}', style: theme.textTheme.bodySmall),
            ],
            if (a.note != null && a.mode != AnswerMode.alinti) ...[
              const SizedBox(height: 8),
              Text(a.note!, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 8),
            if (sol != null)
              _SolutionView(solution: sol, generating: a.generating)
            else if (hasAiText)
              SelectableText.rich(TextSpan(children: [
                for (final s in a.sentences)
                  TextSpan(text: '${s.text} ', style: s.verified ? theme.textTheme.bodyLarge : muted),
              ]))
            else if (a.mode == AnswerMode.alinti || a.quote != null)
              SelectableText(a.mode == AnswerMode.alinti ? a.displayText : '“${a.quote}”',
                  style: theme.textTheme.bodyLarge),
            if (a.generating && sol == null) ...[
              const SizedBox(height: 8),
              Row(children: [
                const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 8),
                Text(hasAiText ? 'Yapay zeka yazıyor…' : 'Yapay zeka belgeyi okuyup açıklıyor…',
                    style: theme.textTheme.bodySmall),
              ]),
            ],
            if (anyUnverified && !a.generating) ...[
              const SizedBox(height: 6),
              Text('Soluk cümleler belgede doğrulanamadı ve sesli okunmadı.', style: theme.textTheme.bodySmall),
            ],
            if (a.mode == AnswerMode.uretken && hasAiText && a.quote != null) ...[
              const SizedBox(height: 12),
              Text('Belgede geçen:', style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              Text('“${a.quote}”', style: theme.textTheme.bodyMedium),
            ],
            if (a.sources.isNotEmpty) ...[
              const Divider(height: 24),
              Text('Kaynaklar', style: theme.textTheme.titleSmall),
              for (final src in a.sources)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(child: Text('K${src.n}')),
                  title: Text(src.chunk.sourceLabel),
                  subtitle: Text(
                    src.chunk.heading.isEmpty || src.chunk.heading == src.chunk.docTitle
                        ? src.quote
                        : '${src.chunk.heading}\n${src.quote}',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: onRead == null
                      ? null
                      : IconButton(
                          tooltip: 'Bu bölümü sesli oku',
                          icon: const Icon(Icons.record_voice_over_outlined),
                          onPressed: () => onRead!(src.chunk.text),
                        ),
                ),
            ],
            if (onConfirm != null || onCorrect != null) ...[
              const Divider(height: 24),
              if (feedback == null)
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('Cevap doğru mu?', style: theme.textTheme.bodyMedium),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.thumb_up_alt_outlined),
                    label: const Text('Doğru'),
                    onPressed: onConfirm,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Yanlış, düzelt'),
                    onPressed: onCorrect,
                  ),
                ])
              else
                Text(
                  feedback! ? 'Onayladın; bu çözüm hatırlanacak.' : 'Düzelttin; bu bilgi öğrenildi.',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Çözülen sorunun görünümü: seçenekler tek tek (uyar ✓ / uymaz ✗ ve
/// gerekçesi), öncüller, seçilen cevap ve açıklaması.
class _SolutionView extends StatelessWidget {
  const _SolutionView({required this.solution, required this.generating});
  final Solution solution;
  final bool generating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = solution.question;
    final isTf = q.kind == QuestionKind.dogruYanlis;
    final answer = solution.answer;
    final evaluated = [...solution.options, ...solution.statements].any((v) => v.fits != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!generating && (answer != null || isTf)) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(solution.summary,
                    style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSecondaryContainer)),
                if (solution.explanation.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(solution.explanation,
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSecondaryContainer)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (q.statements.isNotEmpty) ...[
          Text(isTf ? 'İfadeler' : 'Öncüller', style: theme.textTheme.labelLarge),
          for (final v in solution.statements) _VerdictRow(verdict: v, highlight: false, tf: isTf),
          const SizedBox(height: 8),
        ],
        if (solution.options.isNotEmpty) ...[
          Text(evaluated || !generating ? 'Seçenekler' : 'Seçenekler değerlendiriliyor', style: theme.textTheme.labelLarge),
          for (final v in solution.options) _VerdictRow(verdict: v, highlight: v.label == answer && !generating),
        ],
        if (generating) ...[
          const SizedBox(height: 8),
          Row(children: [
            const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                solution.thinking
                    ? 'Derin düşünüyor… (Ayarlar\'dan kapatılabilir)'
                    : 'Yapay zeka her şıkkı kitaplarındaki bilgilerle tek tek karşılaştırıyor…',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ]),
        ],
      ],
    );
  }
}

class _VerdictRow extends StatelessWidget {
  const _VerdictRow({required this.verdict, required this.highlight, this.tf = false});
  final Verdict verdict;
  final bool highlight;
  final bool tf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = verdict;
    final (icon, color, word) = switch (v.fits) {
      true => (Icons.check_circle, Colors.green.shade700, tf ? 'Doğru' : 'Uyar'),
      false => (Icons.cancel, theme.colorScheme.error, tf ? 'Yanlış' : 'Uymaz'),
      null => (Icons.radio_button_unchecked, theme.colorScheme.outline, ''),
    };
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: highlight ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
            width: highlight ? 2 : 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: highlight ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest,
            child: Text(v.label,
                style: TextStyle(fontSize: 12, color: highlight ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.text, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: highlight ? FontWeight.w700 : null)),
                if (v.reason.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(v.reason, style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(children: [
            Icon(icon, size: 20, color: color),
            if (word.isNotEmpty) Text(word, style: theme.textTheme.labelSmall?.copyWith(color: color)),
          ]),
        ],
      ),
    );
  }
}

/// "Yanlış, düzelt": doğru seçeneği (ve isteğe bağlı açıklamayı) sorar.
class _CorrectionDialog extends StatefulWidget {
  const _CorrectionDialog({required this.parsed, this.current});
  final ParsedQuestion parsed;
  final String? current;

  @override
  State<_CorrectionDialog> createState() => _CorrectionDialogState();
}

class _CorrectionDialogState extends State<_CorrectionDialog> {
  final _text = TextEditingController();
  String? _letter;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.parsed;
    final hasOptions = p.options.isNotEmpty;
    final canSave = hasOptions ? _letter != null : _text.text.trim().length >= 5;
    return AlertDialog(
      title: const Text('Doğrusu ne?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasOptions) ...[
              const Text('Doğru seçeneği seç:'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in p.options)
                  ChoiceChip(
                    label: Text(o.letter),
                    selected: _letter == o.letter,
                    onSelected: o.letter == widget.current ? null : (_) => setState(() => _letter = o.letter),
                  ),
              ]),
              if (_letter != null) ...[
                const SizedBox(height: 6),
                Text('${_letter!}) ${p.option(_letter!)?.text ?? ''}', style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: hasOptions ? 'Neden? (isteğe bağlı)' : 'Doğru cevap / açıklama',
                hintText: hasOptions ? 'ör. Tanımdaki "ışık enerjisi" fotosentezi gösterir.' : null,
              ),
            ),
            const SizedBox(height: 8),
            Text('Bu düzeltme "Öğrettiklerin" olarak saklanır ve kitaplardan önce kullanılır.',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: canSave ? () => Navigator.pop(context, (letter: _letter, text: _text.text)) : null,
          child: const Text('Öğret'),
        ),
      ],
    );
  }
}
