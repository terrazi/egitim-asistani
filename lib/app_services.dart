import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier, compute, debugPrint;
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'ai/llama_engines.dart';
import 'audio/audio_devices.dart';
import 'audio/stt_service.dart';
import 'audio/tts_service.dart';
import 'camera/ocr_service.dart';
import 'core/edition.dart';
import 'core/device_profile.dart';
import 'core/load_guard.dart';
import 'core/model_pack.dart';
import 'core/app_log.dart';
import 'core/system_channel.dart';
import 'rag/answerer.dart';
import 'rag/cloud_answerer.dart';
import 'rag/cloud_engines.dart';
import 'rag/doc_ingest.dart';
import 'rag/embedder.dart';
import 'rag/example_bank.dart';
import 'rag/index_store.dart';
import 'rag/library.dart';
import 'rag/llm_engine.dart' show ChatTurn, TurnRole;
import 'rag/local_mode.dart';
import 'rag/question_parser.dart';
import 'rag/retriever.dart';
import 'rag/solver.dart';
import 'settings/settings_store.dart';
import 'sinav/exam_answers.dart' show answersPart, isNoQuestion, parseAnswerLines;
import 'sinav/exam_prompts.dart' show sourceInstruction;
import 'sinav/exam_sources.dart';
import 'sinav/jpeg_pdf.dart' show jpegsToPdf;

/// Uygulamanın tüm servisleri. Sunucu yok; her şey telefonda.
class AppServices {
  AppServices._({
    required this.settings,
    required this.profile,
    required this.index,
    required this.embedder,
    required this.retriever,
    required this.answerer,
    required this.solver,
    required this.ocr,
    required this.ingestor,
    required this.audioDevices,
    required this.loadGuard,
    required this.libraryRoot,
  });

  final SettingsStore settings;
  final DeviceProfile profile;

  /// En üstte açık olan bölüm Sınav mı (MainShell günceller). Sınav bölümünde "yalnız kulaklık" kuralı
  /// Sınav ayarından, Eğitim bölümünde Eğitim ayarından okunur (yalnız Sınav sürümünde her zaman Sınav ayarı).
  bool examContext = false;

  /// Ses şu an yalnız kulaklıktan mı çıkmalı (telefon hoparlörü kullanılmaz).
  bool get headphonesOnlyNow =>
      (kSinav && (!kEgitim || examContext)) ? settings.examHeadphonesOnly : settings.tutorHeadphonesOnly;
  final IndexStore index;
  final SwitchableEmbedder embedder;
  final Retriever retriever;
  final Answerer answerer;

  /// Test sorularını (çoktan seçmeli, öncüllü, doğru/yanlış) çözer.
  final QuestionSolver solver;
  final OcrService ocr;
  final DocumentIngestor ingestor;
  final AudioDeviceService audioDevices;

  /// Model yüklerken bellek yetmeyip kapanmayı izler.
  final LoadGuard loadGuard;
  static const guardedModels = [LlamaLlmEngine.guardName, LlamaEmbedder.guardName];

  /// Dil modeli yüklenirken uygulama art arda kapandığı için kapatıldı.
  bool llmSuspended = false;

  // ------------------------------------------------------------- kütüphaneler

  /// Hazır kütüphanelerin klasörü.
  final String libraryRoot;

  /// Kurulu hazır kütüphaneler (Vikipedi, MEB…), öncelik sırasıyla.
  List<Library> libraries = const [];

  /// Kurulu kütüphaneleri açar; aramada yalnızca ayarlarda açık olanlar kullanılır.
  Future<void> loadLibraries() async {
    for (final l in libraries) {
      l.dispose();
    }
    libraries = await Library.loadAll(libraryRoot);
    // Yarım kalmış hazır kitap eklemesi varsa tamamla.
    final seed = File('$libraryRoot/hazir-kitaplar.sqlite');
    if (await seed.exists()) await _mergeSeed(seed.path);
  }

  /// Kurulu dil modeli büyük mü (4B "güçlü")? Hızlı çözümün varsayılanını belirler.
  bool largeLlm = false;

  /// Hızlı çözüm etkin mi: ayarda seçilmişse o, seçilmemişse küçük modelde açık.
  bool get fastSolve => settings.fastSolve ?? !largeLlm;

  void applySolveMode() => solver.compact = fastSolve;

  bool libraryEnabled(Library l) => !settings.disabledLibraries.contains(l.id);

  /// Açık İngilizce–Türkçe sözlük (kuruluysa).
  IndexStore? get dictionary {
    for (final l in libraries) {
      if (l.id == 'sozluk' && libraryEnabled(l)) return l.store;
    }
    return null;
  }

  /// Kütüphane paketini kurar. Dönüş: kullanıcıya gösterilecek özet.
  Future<String> importLibraryPack(List<PickedFile> parts) async {
    for (final l in libraries) {
      l.dispose();
    }
    libraries = const [];
    try {
      final r = await LibraryPack.importParts(parts, libraryRoot);
      final added = r.seedIndex == null ? 0 : await _mergeSeed(r.seedIndex!);
      final parts0 = [
        if (r.libraries.isNotEmpty) r.libraries.join(', '),
        if (added > 0) '$added hazır öğrenilmiş kitap',
      ];
      return parts0.isEmpty ? 'Pakette yeni bir şey yoktu.' : '${parts0.join(' ve ')} kuruldu.';
    } finally {
      libraries = await Library.loadAll(libraryRoot);
    }
  }

  Future<void> removeLibrary(Library l) async {
    await Library.remove(l);
    libraries = [for (final x in libraries) if (x.id != l.id) x];
  }

  /// Hazır öğrenilmiş kitapları ana dizine ekler ve geçici dosyayı siler.
  Future<int> _mergeSeed(String path) async {
    var n = 0;
    try {
      n = index.mergeFrom(path);
    } finally {
      for (final suffix in const ['', '-wal', '-shm']) {
        final f = File('$path$suffix');
        if (await f.exists()) await f.delete();
      }
    }
    if (n > 0) unawaited(indexInBackground());
    return n;
  }

  /// Model paketi kuruluysa dolu.
  ModelPack? models;
  TtsService? tts;
  SttService? stt;
  LlamaLlmEngine? llm;
  LlamaEmbedder? semanticEmbedder;

  /// Arka plan anlam dizinlemesi: null = iş yok; 0..1 = ilerleme.
  final ValueNotifier<double?> backgroundIndexing = ValueNotifier<double?>(null);
  bool _indexingRunning = false;

  /// Yeni eklenen kitapların anlam vektörlerini arka planda hesaplar.
  Future<void> indexInBackground() async {
    if (_indexingRunning || semanticEmbedder == null) return;
    if (index.pendingEmbeddings == 0) return;
    _indexingRunning = true;
    backgroundIndexing.value = 0;
    try {
      await ingestor.embedPending(
        onProgress: (d, t) => backgroundIndexing.value = t == 0 ? 1 : d / t,
        shouldStop: () => semanticEmbedder == null,
      );
    } catch (_) {
    } finally {
      _indexingRunning = false;
      backgroundIndexing.value = null;
    }
  }

  /// Model paketi yoksa kullanıcıya gösterilecek açıklama.
  String? modelProblem;

  /// Model kurulu ama telefona ağır gelebilir.
  String? modelWarning;

  static Future<AppServices> create() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final s = await createAt(docsDir.path, libraryRoot: await Library.defaultRoot());
    await s.loadLibraries();
    return s;
  }

  /// [dir] klasöründe kurulur (uygulama belgeler klasörü; testlerde geçici klasör).
  static Future<AppServices> createAt(String dir, {String? libraryRoot}) async {
    final settings = await SettingsStore.load();
    final profile = await DeviceProfile.detect();
    final docsDir = Directory(dir);
    final index = IndexStore.open('${docsDir.path}/indeks.sqlite');
    final embedder = SwitchableEmbedder(HashingEmbedder());

    final ocr = OcrService();
    final store = Directory('${docsDir.path}/belgeler');
    if (!await store.exists()) await store.create(recursive: true);

    final retriever = Retriever(index, embedder);
    final guard = LoadGuard(docsDir.path)..collect(guardedModels);
    late final AppServices services;
    retriever.libraries = () => [
          for (final l in services.libraries)
            if (services.libraryEnabled(l) && l.generalSearch) l.store,
        ];
    services = AppServices._(
      settings: settings,
      profile: profile,
      index: index,
      embedder: embedder,
      retriever: retriever,
      answerer: Answerer(retriever: retriever),
      solver: QuestionSolver(store: index, retriever: retriever),
      ocr: ocr,
      ingestor: DocumentIngestor(store: index, embedder: embedder, ocr: ocr, docsDir: store.path),
      audioDevices: AudioDeviceService(),
      loadGuard: guard,
      libraryRoot: libraryRoot ?? '${docsDir.path}/kutuphaneler',
    );
    services.answerer.dictionary = () => services.dictionary;
    services.solver.dictionary = () => services.dictionary;
    try {
      var bank = await rootBundle.loadString('assets/ornekler/ornekler.jsonl');
      try {
        // Ek çözümlü örnekler (özgün sorular: İngilizce, sözel, Türk dili ve edebiyatı)
        bank = '$bank\n${await rootBundle.loadString('assets/ornekler/ek_ornekler.jsonl')}';
      } catch (_) {}
      final examples = ExampleBank.parse(bank)..userSource = () => settings.userQuestions;
      services.solver.examples = examples;
      // Soru havuzundaki 6.000'e yakın sorunun açıklamalı çözümleri: açılışı bekletmemek için arka planda kurulur.
      unawaited(() async {
        try {
          final pool = await rootBundle.loadString('assets/ornekler/havuz_cozumleri.jsonl');
          examples.poolItems = await compute(ExampleBank.parsePool, pool);
        } catch (e) {
          debugPrint('Havuz çözümleri yüklenemedi: $e');
        }
      }());
    } catch (e) {
      debugPrint('Örnek bankası yüklenemedi: $e');
    }
    return services;
  }

  // ------------------------------------------------------------- modeller

  bool get speechReady => tts != null && stt != null;
  bool get aiReady => llm != null;

  // ------------------------------------------------------------- bulut beyni (Modal)
  CloudAnswerer? _cloud;

  /// İnternetteki Modal RAG cevaplayıcısı. Adres ayarlardan gelir; değişirse
  /// bir sonraki kullanımda güncellenir.
  CloudAnswerer get cloudAnswerer {
    final c = _cloud ??= CloudAnswerer(baseUrl: settings.cloudUrl);
    c.baseUrl = settings.cloudUrl;
    return c;
  }

  // ------------------------------------------------------------- firmalar (çoklu)

  /// Gemini / Claude / ChatGPT / Modal istemcisi (testlerde taklit ağ katmanıyla değiştirilir).
  CloudEngines engines = CloudEngines();

  /// [scope] bölümü için Ayarlar'da işaretli (ve anahtarı girilmiş) modeller,
  /// üstünlük sırasıyla. Boşsa o bölüm eskisi gibi (Modal RAG / telefon) çalışır.
  List<AiModel> activeModels(AiScope scope) {
    if (!settings.cloudEnabled) return const <AiModel>[];
    if (scope == AiScope.sinav && !examRace) {
      // Tek firma: o firmanın anahtarı girilmişse kimliği dolu yuvaları, yuva sırasıyla.
      final firm = AiFirm.values.firstWhere((f) => f.name == settings.examSolver, orElse: () => AiFirm.gemini);
      final cfg = settings.engines;
      if ((cfg.keys[firm] ?? '').isEmpty) return const <AiModel>[];
      return [for (final m in cfg.models[firm]!) if (m.filled) m];
    }
    return settings.engines.active(scope);
  }

  /// Sınav soruları "Sınav" işaretli modellerin hepsine aynı anda mı gidiyor (çoklu), yoksa tek firmanın
  /// modellerine sırayla mı?
  bool get examRace => settings.examSolver == 'multi';

  // ------------------------------------------------------------- yerel yapay zeka (listede)

  /// Yerel modelin yapay zeka listesindeki yeri; model kurulu değilse 'off' (Windows: AnswerService.local_mode).
  String get localMode => effectiveLocalMode(settings.localMode, llm != null || localChat != null);

  /// Sınav sorusunu yalnız yerel model cevaplayacak: "Yalnız yerel model" seçili ya da yerel model listede ve öteki modellerin hiçbiri
  /// girilmemiş (Windows: hata türü "local").
  bool get localAlone => localMode == 'only' || (localMode != 'off' && activeModels(AiScope.sinav).isEmpty);

  /// Yerel modelin cevaplarında görünen "model" (üstünlük sırası her zaman ötekilerin altında).
  static const AiModel localAiModel = AiModel(firm: AiFirm.modal, id: 'yerel', name: localName, rank: 99);

  /// Sınama için yerel modelin yerine geçen işlev (sistem talimatı, istem) -> ham cevap.
  Future<String> Function(String system, String prompt)? localChat;

  /// Yerel modelin bağlamı (belirteç): soru yazısı buna sığan parçalarla sorulur (küçük bellekli telefonda 2048).
  int localContext = 4096;

  /// Yerel model Sınav sorusu üzerinde çalışırken true. Sınav ekranı bu sırada kamerayı kapatır (bellek ve işlemci yalnız modele
  /// kalsın; otomatik taramada kamera açık kalır), bitince yeniden açar.
  final ValueNotifier<bool> localBusy = ValueNotifier<bool>(false);

  int _localRuns = 0;
  Future<void> _localQueue = Future<void>.value();

  /// Yerel modele sırayla sorar (aynı anda tek üretim: PDF parçaları da sıraya girer). Küçük bellekli telefonda (iPhone 12 mini gibi)
  /// iş bitince model bellekten bırakılır; sonraki taramada kamera ile model aynı anda bellekte durmaz (gerekince yeniden yüklenir).
  Future<String> _runLocal(Future<String> Function() work) {
    final done = Completer<String>();
    final previous = _localQueue;
    _localQueue = done.future.then<void>((_) {}, onError: (Object _) {});
    () async {
      try {
        await previous;
      } catch (_) {}
      _localRuns++;
      localBusy.value = true;
      try {
        if (_localRuns == 1) await _semanticOff();
        done.complete(await work());
      } catch (e, st) {
        done.completeError(e, st);
      } finally {
        _localRuns--;
        if (_localRuns == 0) {
          if (profile.lowMemory && localChat == null && (llm?.loaded ?? false)) {
            // Küçük bellekli telefon: model bırakılır ve kamera ancak bellek gerçekten geri gelince açılır (bırakma bitmeden kamera
            // açılınca ikisi bir an birlikte bellekte durup iPhone programı kapatabiliyor). Günlük hemen diske yazılır.
            // Son üretimin motor içinde tamamen bitmesi beklenir (en çok 5 sn), sonra bırakılır: üretim sürerken bırakmak
            // telefonda programı düşürebiliyor.
            for (var i = 0; i < 20 && (llm?.busy ?? false); i++) {
              await Future<void>.delayed(const Duration(milliseconds: 250));
            }
            await Future<void>.delayed(const Duration(milliseconds: 500));
            final before = await _availMb();
            AppLog.add('[yerel] is bitti; dil modeli birakiliyor (bos bellek ${before ?? '?'} MB)');
            AppLog.flush();
            try {
              await llm?.release();
            } catch (_) {}
            await _waitMemoryBack(before);
          }
          _semanticOn();
          localBusy.value = false;
        }
      }
    }();
    return done.future;
  }

  static String _errorText(Object e) => e is EngineError ? e.message : '$e';

  Embedder? _semanticSaved;

  /// Küçük bellekli telefonda yerel model çalışırken anlam modeli (kitap araması için) bellekte durmaz ve yeniden yüklenmez: soru
  /// başına kitap kanıtı aranırken anlam modeli dil modelinin yanına yüklenince iPhone programı kapatabiliyordu. Arama bu sürede
  /// kelime eşleşmesiyle yapılır; iş bitince anlam modeli yeniden kullanılır (gerekince yüklenir).
  Future<void> _semanticOff() async {
    if (!profile.lowMemory) return;
    final e = semanticEmbedder;
    if (e == null) return;
    if (identical(embedder.inner, e)) {
      _semanticSaved = e;
      embedder.inner = HashingEmbedder();
    }
    if (e.loaded && !e.busy) {
      debugPrint('[bellek] yerel model calisirken anlam modeli birakiliyor');
      await _safe(e.release());
    }
  }

  void _semanticOn() {
    final e = _semanticSaved;
    _semanticSaved = null;
    if (e != null && identical(semanticEmbedder, e)) embedder.inner = e;
  }

  /// Programın kullanabileceği boş bellek (iPhone) / sistemin boş belleği (Android), MB; okunamazsa null.
  static Future<int?> _availMb() async {
    try {
      final st = await SystemChannel.deviceStatus().timeout(const Duration(seconds: 2));
      final v = st['availRamMb'];
      if (v is num && v > 0) return v.toInt();
    } catch (_) {}
    return null;
  }

  /// Model bırakıldıktan sonra belleğin geri gelmesi beklenir (en çok 4 sn): bırakma arka planda sürerken kamera açılmasın.
  Future<void> _waitMemoryBack(int? before) async {
    int? now;
    for (var i = 0; i < 16; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      now = await _availMb();
      if (before == null || (now != null && now >= before + 600)) break;
    }
    AppLog.add('[bellek] dil modeli birakildi: bos bellek ${before ?? '?'} -> ${now ?? '?'} MB');
    AppLog.flush();
  }

  /// Yerel modelin cevabı (Windows: _local_reply). Soru yazısı yoksa ya da model cevap veremezse EngineError (status -2).
  /// [onLine]: tam sayfada her soru çözülür çözülmez cevap satırı ("Soru N, X") verilir (hepsi bitmeden söylenebilsin).
  Future<RaceAnswer> _localReply(Future<String?> Function() localText, int? expected, bool Function()? cancelled,
      {void Function(String line)? onLine}) async {
    if (cancelled?.call() ?? false) throw const EngineError('Durduruldu.');
    String? text;
    try {
      text = await localText();
    } catch (e) {
      debugPrint('[yerel] soru yazisi alinamadi: $e');
      text = null;
    }
    if (text == null || text.trim().isEmpty) throw const EngineError(localNoteNoText, status: -2);
    final question = text;
    final began = DateTime.now();
    String clean;
    try {
      final fake = localChat;
      final engine = llm;
      if (fake == null && engine == null) throw const EngineError('model kurulu değil');
      Future<String> once(String prompt) => fake != null
          ? fake(localExamSystem, prompt)
          : engine!
              .chat([ChatTurn(TurnRole.system, localExamSystem), ChatTurn(TurnRole.user, prompt)], maxTokens: 160, temperature: 0.1)
              .join();
      // Bütün parçalar tek iş: kamera arada açılmaz, model arada bellekten bırakılmaz. Önce telefondaki eğitilmiş biçim: yazı
      // sorulara bölünür (ortak parça her soruya eklenir), her soru Soru Çöz'deki çözücüyle tek tek çözülür; soru ayrılamazsa eski yol.
      clean = await _runLocal(() async =>
          (fake == null && engine != null ? await _solveLocalByQuestion(question, expected, cancelled, onLine: onLine) : null) ??
          await _solveLocal(once, question.split(frameSep).first, expected, cancelled));
    } catch (e) {
      if (cancelled?.call() ?? false) throw const EngineError('Durduruldu.');
      throw EngineError(localFmt(localNoteFailed, _errorText(e)), status: -2);
    }
    if (cancelled?.call() ?? false) throw const EngineError('Durduruldu.');
    final answers = parseAnswerLines(answersPart(clean));
    if (answers.isEmpty && !isNoQuestion(clean)) throw EngineError(localFmt(localNoteFailed, 'cevap satırı yok'), status: -2);
    debugPrint('[yerel] yerel model cevapladi: ${answers.length} soru, ${DateTime.now().difference(began).inSeconds} sn');
    return RaceAnswer(localAiModel, clean);
  }

  /// Okunan yazıyı sorulara böler ([splitExam]: birkaç soruya ortak parça her birine eklenir) ve her soruyu Soru Çöz'deki çözücüyle
  /// (eğitilmiş modelin istemi; mantıkta koşul çözücü, sayısalda denklem, bilgi sorusunda kitaplar) tek tek çözer. Cevap satırları
  /// "Soru N, X"; numaralı ve en az iki şıklı soru ayrılamadıysa ya da hiçbir soru cevaplanamadıysa null (eski yol denenir).
  Future<String?> _solveLocalByQuestion(String text, int? expected, bool Function()? cancelled,
      {void Function(String line)? onLine}) async {
    // kareler arası oylama için harf üçlüsü modeli (bir kez yüklenir)
    if (!qualityTableLoaded) {
      try {
        setQualityTable(await rootBundle.loadString('assets/ocr/harf3.json'));
      } catch (_) {}
    }
    final qs = [
      for (final q in splitQuestions(text, expected))
        if (q.$1 != null && q.$3.length >= 2 && q.$3.length <= 5) q
    ];
    if (qs.isEmpty) return null;
    debugPrint('[yerel] yazida ${qs.length} soru ayrildi: ${qs.map((q) => q.$1).join(', ')}');
    final extra = settings.examExtraInstruction.trim();
    final lines = <String>[];
    for (final (n, body, opts) in qs) {
      if (cancelled?.call() ?? false) break;
      final sw = Stopwatch()..start();
      String? got;
      final block = [
        if (extra.isNotEmpty) 'Ek talimat: $extra',
        body,
        for (final (l, t) in opts) '$l) $t',
      ].join('\n');
      try {
        final parsed = parseQuestion(block);
        if (!parsed.isSolvable || parsed.options.length < 2) continue;
        final a = await solver.solve(parsed, useAi: true, deepThinking: settings.deepThinking);
        final letter = a.solution?.answer?.trim().toUpperCase();
        if (letter != null && RegExp(r'^[A-E]$').hasMatch(letter)) {
          lines.add('Soru $n, $letter');
          got = letter;
          if (n != null) {
            try {
              onLine?.call('Soru $n, $letter');
            } catch (_) {}
          }
        }
      } catch (e) {
        debugPrint('[yerel] $n. soru cozulemedi: $e');
      }
      // her soruda süre ve boş bellek (kapanma olursa günlükte nerede olduğu görünsün)
      if (profile.lowMemory) {
        debugPrint('[yerel] $n. soru: ${got ?? '-'} (${sw.elapsed.inSeconds} sn, bos bellek ${await _availMb() ?? '?'} MB)');
      }
    }
    return lines.isEmpty ? null : mergeLocalAnswers([lines.join('\n')]);
  }

  /// Soru yazısı modelin bağlamına sığmıyorsa soru başlarından parçalara bölünür, parçalar sırayla sorulur, cevaplar birleştirilir;
  /// bir parça yine sığmazsa ikiye bölünüp bir kez daha denenir (Windows: LocalAI.solve_exam). Hiç cevap yoksa ilk hata.
  Future<String> _solveLocal(Future<String> Function(String prompt) once, String text, int? expected, bool Function()? cancelled) async {
    final extra = settings.examExtraInstruction;
    Future<String> part(String chunk, int? exp, int depth) async {
      final String raw;
      try {
        raw = await once(localExamPrompt(chunk, exp, extra));
      } catch (e) {
        if (depth <= 0 || !localTooLong(_errorText(e)) || chunk.length < 400) rethrow;
        final halves = localChunks(chunk, chunk.length ~/ 2 + 1);
        final parts = <String>[];
        Object? error;
        for (var j = 0; j < halves.length; j++) {
          try {
            parts.add(await part(halves[j], j == 0 ? exp : null, depth - 1));
          } catch (le) {
            error ??= le;
          }
        }
        if (parts.isEmpty) throw error ?? e;
        return mergeLocalAnswers(parts);
      }
      return cleanLocalAnswers(raw, exp);
    }

    // Android'de bellek sınırdaysa model küçük bağlamla açılır: parçalar açık modelin bağlamına göre bölünür.
    final engine = llm;
    if (engine is LlamaLlmEngine) {
      await engine.warmUp();
      localContext = engine.context;
    }
    final chunks = localChunks(text, localBudget(localContext));
    if (chunks.length > 1) {
      debugPrint('[yerel] soru yazisi ${text.length} harf: ${chunks.length} parcada soruluyor (baglam $localContext)');
    }
    final parts = <String>[];
    Object? error;
    for (var i = 0; i < chunks.length; i++) {
      if (cancelled?.call() ?? false) throw const EngineError('Durduruldu.');
      try {
        parts.add(await part(chunks[i], i == 0 ? expected : null, 1));
      } catch (e) {
        debugPrint('[yerel] parca ${i + 1}/${chunks.length} cevaplanamadi: ${_errorText(e)}');
        error ??= e;
      }
    }
    final clean = mergeLocalAnswers(parts);
    if (clean.isEmpty && error != null) throw error;
    return clean;
  }

  static List<(int?, String)> _pairs(RaceAnswer r) => [for (final a in parseAnswerLines(answersPart(r.text))) (a.number, a.option)];

  /// Sınav sorusunu yapay zeka listesine göre sorar: öteki modeller (tek firma ya da çoklu) ve yerel model ([localMode]).
  /// [localText]: yerel modele verilecek soru yazısını veren işlev (yalnız gerekince çağrılır); null ise yerel model kullanılmaz.
  /// [expected]: numarası okunamayan ilk sorunun numarası (yerel model için). Windows: AnswerService.ask.
  Future<RaceAnswer> solveSinav(
    Future<String> Function(AiModel model) ask, {
    void Function(RaceAnswer answer, {required bool first, required bool speak})? onAnswer,
    bool Function()? cancelled,
    bool Function(String text)? valid,
    bool reread = true,
    Future<String?> Function()? localText,
    int? expected,
  }) async {
    // Öteki modellerin hiçbiri girilmemişse yerel model tek başına sorulur ("anahtar girilmemiş" yerine onun sonucu ya da hatası)
    final alone = localMode != 'off' && localMode != 'only' && localText != null && activeModels(AiScope.sinav).isEmpty;
    if (localMode == 'only' || alone) {
      // Yalnız yerel model: öteki modeller hiç sorulmaz
      if (localText == null) throw const EngineError(localNoteOnlyUnsupported, status: -2);
      final live = _LiveLocal(onAnswer);
      var local = await _localReply(localText, expected, cancelled, onLine: live.line);
      if (alone) local = local.withNotes([...local.notes, localNoteNoCloud]);
      live.finish(local);
      return local;
    }
    final mode = localText == null ? 'off' : localMode;
    Future<RaceAnswer> cloud(void Function(RaceAnswer answer, {required bool first, required bool speak})? update) =>
        _solveCloud(ask, onAnswer: update, cancelled: cancelled, valid: valid, reread: reread);
    if (mode == 'off') return cloud(onAnswer);
    if (mode == 'fallback') {
      try {
        return await cloud(onAnswer);
      } catch (e, st) {
        if (cancelled?.call() ?? false) rethrow;
        final RaceAnswer local;
        final live = _LiveLocal(onAnswer);
        try {
          local = await _localReply(localText!, expected, cancelled, onLine: live.line);
        } catch (le) {
          debugPrint('[yerel] ötekiler cevap veremedi, yerel model de veremedi: ${_errorText(le)}');
          Error.throwWithStackTrace(e, st);
        }
        final out = local.withNotes([localNoteFallback, 'Ötekilerin hatası: ${_errorText(e)}']);
        live.finish(out);
        return out;
      }
    }
    if (mode == 'last') return _solveLocalLast(cloud, onAnswer, cancelled, localText!, expected);
    return _solveLocalFirst(cloud, onAnswer, cancelled, localText!, expected);
  }

  /// Son sırada: önce ötekiler (cevap hemen okunur), sonra yerel model; farklı dediği sorular nota ve [RaceAnswer.localSay]'e eklenir.
  /// Ötekiler cevap veremezse yerel modelin cevabı kullanılır.
  Future<RaceAnswer> _solveLocalLast(
    Future<RaceAnswer> Function(void Function(RaceAnswer answer, {required bool first, required bool speak})? update) cloud,
    void Function(RaceAnswer answer, {required bool first, required bool speak})? onAnswer,
    bool Function()? cancelled,
    Future<String?> Function() localText,
    int? expected,
  ) async {
    var streamed = false;
    RaceAnswer reply;
    try {
      reply = await cloud((a, {required bool first, required bool speak}) {
        streamed = true;
        onAnswer?.call(a, first: first, speak: speak);
      });
    } catch (e, st) {
      if (cancelled?.call() ?? false) rethrow;
      final RaceAnswer local;
      final live = _LiveLocal(onAnswer);
      try {
        local = await _localReply(localText, expected, cancelled, onLine: live.line);
      } catch (_) {
        Error.throwWithStackTrace(e, st);
      }
      final out = local.withNotes([localNoteFallback, 'Ötekilerin hatası: ${_errorText(e)}']);
      live.finish(out);
      return out;
    }
    if (!streamed) onAnswer?.call(reply, first: true, speak: true);
    final RaceAnswer local;
    try {
      local = await _localReply(localText, expected, cancelled);
    } catch (le) {
      return reply.withNotes([...reply.notes, _errorText(le)]);
    }
    final (same, diffs) = compareAnswers(_pairs(reply), _pairs(local));
    return reply.withNotes([...reply.notes, localDifferenceNote(same, diffs)], localSay: localDifferenceSpoken(diffs));
  }

  /// İlk sırada: ötekiler arka planda sorulurken yerel modelin cevabı önce okunur; ötekilerin cevabı gelince cevap yenilenir
  /// (farklıysa ve "cevap değişince yeniden sesli oku" açıksa yeniden okunur).
  Future<RaceAnswer> _solveLocalFirst(
    Future<RaceAnswer> Function(void Function(RaceAnswer answer, {required bool first, required bool speak})? update) cloud,
    void Function(RaceAnswer answer, {required bool first, required bool speak})? onAnswer,
    bool Function()? cancelled,
    Future<String?> Function() localText,
    int? expected,
  ) async {
    final reread = settings.engines.raceReread;
    var shown = false;
    var localDone = false;
    RaceAnswer? local;
    (RaceAnswer, bool)? pending;
    RaceAnswer? lastOut;
    var localError = '';

    void emit(RaceAnswer a, bool speak) {
      final first = !shown;
      shown = true;
      onAnswer?.call(a, first: first, speak: speak);
    }

    void forward(RaceAnswer reply, bool speak) {
      var out = reply;
      final l = local;
      if (l != null) {
        final (_, diffs) = compareAnswers(_pairs(reply), _pairs(l));
        out = reply.withNotes([...reply.notes, localFmt(diffs.isNotEmpty ? localNoteFirstChanged : localNoteFirstSame, reply.model.label)]);
        speak = diffs.isNotEmpty && reread;
      } else if (lastOut == null && localError.isNotEmpty && !reply.notes.contains(localError)) {
        out = reply.withNotes([...reply.notes, localError]); // yerel model neden önce cevap vermedi
      }
      lastOut = out;
      emit(out, speak);
    }

    RaceAnswer? cloudReply;
    Object? cloudError;
    final cloudDone = cloud((a, {required bool first, required bool speak}) {
      if (!localDone) {
        pending = (a, speak);
        return;
      }
      forward(a, speak);
    }).then<void>((r) {
      cloudReply = r;
    }, onError: (Object e) {
      cloudError = e;
    });
    try {
      final l = (await _localReply(localText, expected, cancelled)).withNotes([localNoteFirst]);
      emit(l, true);
      local = l;
    } catch (le) {
      debugPrint('[yerel] ilk sirada yerel model cevap veremedi: ${_errorText(le)}');
      localError = _errorText(le);
    }
    localDone = true;
    final p = pending;
    pending = null;
    if (p != null) forward(p.$1, p.$2);
    await cloudDone;
    if (cancelled?.call() ?? false) throw const EngineError('Durduruldu.');
    final reply = cloudReply;
    if (reply != null) {
      if (lastOut == null) forward(reply, true); // cevap akışla gelmedi
      return lastOut!;
    }
    final l = local;
    if (l != null) return l.withNotes([...l.notes, 'Öteki modeller cevap veremedi: ${_errorText(cloudError ?? 'bilinmeyen hata')}']);
    throw cloudError ?? const EngineError('Yapay zeka cevap vermedi.');
  }

  /// Öteki modellere (yerel model olmadan) sorar: çokluysa yarış (ilk cevap hemen, üst sıradaki gelince güncellenir),
  /// tek firmaysa modeller sırayla. [onAnswer] her geçerli cevapta çağrılır.
  Future<RaceAnswer> _solveCloud(
    Future<String> Function(AiModel model) ask, {
    void Function(RaceAnswer answer, {required bool first, required bool speak})? onAnswer,
    bool Function()? cancelled,
    bool Function(String text)? valid,
    bool reread = true,
  }) async {
    final models = activeModels(AiScope.sinav);
    final cfg = settings.engines;
    if (examRace) {
      return raceModels(
        models,
        ask,
        count: cfg.raceCount,
        override: cfg.raceOverride,
        reread: reread && cfg.raceReread,
        wait: Duration(seconds: cfg.raceWaitSeconds),
        cancelled: cancelled,
        onAnswer: onAnswer,
      );
    }
    // Yakın zamanda cevap vermeyen modeller sona, en son cevap veren öne (Windows: file_order; eski lastAnsweredModel)
    double now() => DateTime.now().millisecondsSinceEpoch / 1000.0;
    final ordered = sinavChainOrder(models, _slowUntil, now(), settings.examLastAnswered);
    final answer = await chainModels(ordered, ask, valid: valid, cancelled: cancelled, pause: chainPause, onError: (m, e) {
      if (e is EngineError && (e.timedOut || e.status == 429)) _slowUntil['${m.firm.name}|${m.id}'] = now() + slowPenalty;
    });
    _slowUntil.remove('${answer.model.firm.name}|${answer.model.id}');
    final tag = sinavOrderTag(answer.model);
    if (tag != settings.examLastAnswered) unawaited(settings.setExamLastAnswered(tag));
    onAnswer?.call(answer, first: true, speak: true);
    return answer;
  }

  /// Yakın zamanda süresinde cevap vermeyen ya da kotası dolan modeller (kimlik -> ne zamana kadar sona alınır, sn).
  final Map<String, double> _slowUntil = {};

  /// Cevap vermeyen model bu kadar süre sona alınır (sn; Windows: SLOW_PENALTY).
  static const double slowPenalty = 300;

  /// Cevapları Gemini sesiyle okuma (eski geminiVoice).
  GeminiVoice geminiVoice = GeminiVoice();

  /// Tek firma sırasında iki tur arasındaki bekleme (sınamada kısaltılır).
  Duration chainPause = const Duration(seconds: 3);

  /// Tek bir modele sorar (anahtar ayarlardan alınır).
  Future<String> askModel(
    AiModel m, {
    required String system,
    required String text,
    Uint8List? jpeg,
    List<Uint8List>? jpegs,
    AskOptions? options,
  }) =>
      engines.ask(m, settings.engines.keys[m.firm] ?? '',
          system: system, text: text, jpeg: jpeg, jpegs: jpegs, options: options);

  /// Sınav taraması / PDF isteklerinin ayarları (Ayarlar > Sınav).
  AskOptions get examOptions => AskOptions(
        thinking: settings.examThinking,
        highResolution: settings.examHighResolution,
        timeout: Duration(seconds: settings.examWaitLimit),
        sourceStores: settings.examUseSources ? sources.requestStores : const <String>[],
        sourceInstruction: sourceInstruction,
        largeUpload: settings.examLargeUpload,
        uploader: _uploadPdf,
      );

  /// "Büyük dosyayı yükle": görüntülerden PDF yapılıp Gemini'ye dosya olarak yüklenir (Google 48 saat saklar). Dönüş: dosya adresi.
  Future<String?> _uploadPdf(List<Uint8List> images, String key) async {
    final pdf = jpegsToPdf(images, title: 'Tarama');
    if (pdf == null) return null;
    try {
      return await sources.api.uploadFile(pdf, 'application/pdf', 'tarama.pdf', key);
    } catch (e) {
      debugPrint('[sinav] PDF dosya olarak yüklenemedi ($e); görüntüler isteğin içinde gidiyor');
      return null;
    }
  }

  /// Kaynaklara göre cevaplama: Gemini dosya deposundaki kitaplar ve notlar.
  late final ExamSources sources = ExamSources(
    api: SourceApi(),
    key: () => settings.engines.keys[AiFirm.gemini] ?? '',
    section: () => settings.examSourceSection,
    readStores: () => settings.examSourceStores,
    writeStores: settings.setExamSourceStores,
  );

  /// Kameradan en son okunan kare (Sınav: görebilen modellere görüntü olarak gider).
  Uint8List? lastCapture;

  /// Bulut beyni kullanılabilir mi? (Ayar açık ve adres dolu.) İnternetin
  /// gerçekten olup olmadığı istek anında anlaşılır; yoksa yerele düşülür.
  bool get cloudReady => settings.cloudEnabled && settings.cloudUrl.isNotEmpty;

  /// Anlam modeli yüklenirken uygulama art arda kapandığı için kapatıldı.
  bool get embedSuspended => models?.hasEmbed == true && semanticEmbedder == null;

  /// Arama dizini farklı bir vektörleyiciyle oluşturulmuşsa (ör. model
  /// paketi sonradan kuruldu) yeniden dizinleme önerilir.
  bool get needsReindex {
    final indexedWith = index.getMeta('embedder');
    return indexedWith != null && indexedWith != embedder.id && index.chunkCount > 0;
  }

  /// Paketteki modelleri bağlar. Modeller ilk kullanımda belleğe yüklenir.
  Future<void> attachModels(ModelPack m) async {
    await releaseModels();
    models = m;
    modelWarning = null;
    llm = null;
    semanticEmbedder = null;
    tts = TtsService(
      m,
      speed: () => settings.speechSpeed,
      outputDeviceId: () => audioDevices.resolveOutputId(settings.outputKey),
      threads: profile.ttsThreads,
      volume: () => settings.speechVolume,
      headphonesOnly: () => headphonesOnlyNow,
    );
    stt = SttService(m, threads: profile.asrThreads, releaseAfterUse: profile.lowMemory, language: () => settings.speechLanguage);

    final llmCrashes = loadGuard.crashes(LlamaLlmEngine.guardName);
    llmSuspended = m.hasLlm && llmCrashes >= 2;
    if (llmSuspended) {
      modelWarning = 'Dil modeli yüklenirken ya da cevap üretirken uygulama $llmCrashes kez kapandı; telefonun belleği yetmiyor olabilir. '
          'Sorular şimdilik yapay zeka olmadan, kitaplardan arayarak cevaplanıyor. '
          'Ayarlar > Yapay zeka > "Dil modelini yeniden dene".';
    } else if (llmCrashes == 1) {
      modelWarning = 'Dil modeli geçen sefer yüklenirken ya da cevap üretirken uygulama kapandı. Yeniden, daha temkinli denenecek; '
          'tekrar olursa yapay zeka kapatılır, kitap araması çalışmaya devam eder.';
    }
    if (m.hasLlm && !llmSuspended) {
      // 4B "güçlü" model 8 GB altı telefonda belleği zorlar: uyar (yine de dene).
      try {
        final gb = File(m.llmModel).lengthSync() / (1024 * 1024 * 1024);
        largeLlm = gb > 2.0;
        if (gb > 2.0 && profile.totalRamMb > 0 && profile.totalRamMb < 7 * 1024) {
          modelWarning = 'Kurulu dil modeli (${m.llmName}) bu telefonun belleği için büyük; yavaşlık veya kapanma '
              'olursa paketi "dengeli" seçeneğiyle yeniden hazırla.';
        }
      } catch (_) {}
      llm = LlamaLlmEngine(
        modelPath: m.llmModel,
        displayName: m.llmName,
        contextSize: localContext = profile.lowMemory ? 2048 : m.llmContext,
        threads: profile.llmThreads,
        guard: loadGuard,
        // iPhone: Metal (ekran kartı) okuma ve yazmayı birkaç kat hızlandırır. Önceki açılış
        // yükleme sırasında kapandıysa işlemciyle denenir. Android'de Vulkan cihaza göre
        // yanlış metin üretebildiği için işlemci kullanılır.
        gpu: Platform.isIOS && loadGuard.crashes(LlamaLlmEngine.guardName) == 0,
      )
        ..makeRoom = _makeRoomForLlm
        ..cautious = llmCrashes >= 1;
    }
    answerer.llm = llm;
    solver.llm = llm;
    // Bağlam modelin açılışında belleğe göre belirlenir (2048 olabilir): çözücü istemi buna göre kısaltır.
    solver.contextLimit = () async {
      final e = llm;
      if (e == null) return 0;
      await e.warmUp();
      return e.context;
    };
    applySolveMode();

    final embedCrashes = loadGuard.crashes(LlamaEmbedder.guardName);
    if (m.hasEmbed && embedCrashes >= 2) {
      modelWarning ??= 'Anlam modeli yüklenirken uygulama $embedCrashes kez kapandı; arama kelime eşleşmesiyle yapılıyor.';
    }
    if (m.hasEmbed && embedCrashes < 2) {
      final e = LlamaEmbedder(
        modelPath: m.embedModel,
        dims: m.embedDims,
        threads: math.max(2, profile.llmThreads - 2),
        guard: loadGuard,
      )..mayLoad = () => _embedderMayLoad(m.embedModel);
      semanticEmbedder = e;
      embedder.inner = e;
      ingestor.deferEmbeddings = true;
    } else {
      embedder.inner = HashingEmbedder();
      ingestor.deferEmbeddings = false;
    }
    modelProblem = modelWarning;
  }

  /// Kullanıcı "yeniden dene" dedi: kapanma sayaçları sıfırlanır, modeller
  /// yeniden bağlanır.
  Future<void> retrySuspendedModels() async {
    for (final n in guardedModels) {
      loadGuard.reset(n);
    }
    final m = models;
    if (m != null) await attachModels(m);
  }

  /// Ayarlarda seçili mikrofon bugün takılı mı? Değilse null (telefonun
  /// kendi mikrofonu kullanılır).
  Future<MicOption?> resolveMic() async {
    if (settings.micId == null) return null;
    try {
      final list = await audioDevices.listInputs();
      return audioDevices.resolveMic(list, settings.micId, settings.micLabel);
    } catch (_) {
      return null;
    }
  }

  /// Uygulama uzun süre arka planda kalınca modeller bellekten çıkarılır
  /// (telefon kasmasın); ilk kullanımda yeniden yüklenir.
  /// Sınav kamerası açılırken çağrılır: dil modeli (yaklaşık 1–2,6 GB) bellekte boşta duruyorsa bırakılır; kamera ile büyük model
  /// aynı anda bellekte durunca Android programı kapatabilir. Gerekince (yerel model, Soru Çöz) yeniden yüklenir.
  Future<void> freeForCamera() async {
    final l = llm;
    if (l == null || !l.loaded || l.busy || localBusy.value) return;
    debugPrint('[bellek] Sinav kamerasi icin dil modeli birakiliyor');
    await _safe(l.release());
  }

  /// Anlam modeli yüklenmeden önce (küçük bellekli telefon): dil modeli bellekteyken programa kalan bellek anlam modeline
  /// yetmiyorsa iki model yan yana açılmaz (iPhone'da programın kapanma nedeni). Dil modeli boştaysa bırakılır (gerekince yeniden
  /// yüklenir); çalışıyorsa bu arama kelime eşleşmesiyle yapılır.
  Future<bool> _embedderMayLoad(String path) async {
    if (!profile.lowMemory) return true;
    final l = llm;
    if (l == null || !l.loaded) return true;
    var fileMb = 330;
    try {
      fileMb = File(path).lengthSync() ~/ (1024 * 1024);
    } catch (_) {}
    final free = await _availMb();
    if (free != null && free >= fileMb * 2 + 400) return true;
    if (l.busy || localBusy.value) {
      debugPrint('[bellek] dil modeli calisiyor, bellek az ($free MB): anlam modeli acilmadi');
      return false;
    }
    debugPrint('[bellek] anlam modeline yer acmak icin bostaki dil modeli birakiliyor ($free MB bos)');
    await _safe(l.release());
    return true;
  }

  bool _pressureRunning = false;
  DateTime _lastPressure = DateTime.fromMillisecondsSinceEpoch(0);

  /// Telefon bellek uyarısı verdi (iPhone'da sık gelir): resim önbelleği boşaltılır; programa kalan bellek azsa boştaki anlam
  /// modeli, daha da azsa boştaki dil modeli bırakılır (gerekince yeniden yüklenir). Çalışan iş (çözüm, okuma) durdurulmaz.
  Future<void> onMemoryPressure() async {
    if (_pressureRunning) return;
    final now = DateTime.now();
    if (now.difference(_lastPressure) < const Duration(seconds: 5)) return;
    _lastPressure = now;
    _pressureRunning = true;
    try {
      try {
        PaintingBinding.instance.imageCache.clear();
      } catch (_) {}
      if (!profile.lowMemory) return;
      final free = await _availMb();
      if (free == null) return;
      final e = semanticEmbedder;
      if (free < 900 && e != null && e.loaded && !e.busy) {
        debugPrint('[bellek] uyari: bostaki anlam modeli birakiliyor ($free MB)');
        await _safe(e.release());
      }
      final l = llm;
      if (free < 600 && l != null && l.loaded && !l.busy && !localBusy.value) {
        debugPrint('[bellek] uyari: bostaki dil modeli birakiliyor ($free MB)');
        await _safe(l.release());
      }
    } finally {
      _pressureRunning = false;
    }
  }

  /// Dil modeli açılırken bellek sınırdaysa: boştaki anlam modeli bırakılır (gerekince yeniden yüklenir).
  Future<void> _makeRoomForLlm() async {
    final e = semanticEmbedder;
    if (e == null || !e.loaded || e.busy) return;
    debugPrint('[bellek] dil modeline yer acmak icin anlam modeli birakiliyor');
    await _safe(e.release());
  }

  Future<void> releaseModels() async {
    answerer.cancel();
    solver.cancel();
    await _safe(tts?.release());
    await _safe(stt?.release());
    await _safe(llm?.release());
    await _safe(semanticEmbedder?.release());
  }

  static Future<void> _safe(Future<void>? f) async {
    try {
      await f;
    } catch (_) {}
  }

  Future<void> stopSpeaking() async {
    try {
      await tts?.stop();
    } catch (_) {}
  }
}

/// Yerel modelin tam sayfa cevaplarını soru soru iletir: her soru çözülür çözülmez "Soru N, X" kaydedilip söylenir; iş bitince
/// bütün cevap (notlarıyla) bir kez daha kaydedilir ama yeniden söylenmez (soru soru söylendiyse).
class _LiveLocal {
  _LiveLocal(this.onAnswer);
  final void Function(RaceAnswer answer, {required bool first, required bool speak})? onAnswer;
  var _count = 0;

  void Function(String line)? get line => onAnswer == null
      ? null
      : (String l) {
          onAnswer!(RaceAnswer(AppServices.localAiModel, l), first: _count == 0, speak: true);
          _count++;
        };

  void finish(RaceAnswer answer) => onAnswer?.call(answer, first: _count == 0, speak: _count == 0);
}
