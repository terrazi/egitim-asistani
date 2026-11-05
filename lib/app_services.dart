import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:path_provider/path_provider.dart';

import 'ai/llama_engines.dart';
import 'audio/audio_devices.dart';
import 'audio/stt_service.dart';
import 'audio/tts_service.dart';
import 'camera/ocr_service.dart';
import 'core/device_profile.dart';
import 'core/load_guard.dart';
import 'core/model_pack.dart';
import 'rag/answerer.dart';
import 'rag/doc_ingest.dart';
import 'rag/embedder.dart';
import 'rag/index_store.dart';
import 'rag/retriever.dart';
import 'rag/solver.dart';
import 'settings/settings_store.dart';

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
  });

  final SettingsStore settings;
  final DeviceProfile profile;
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
    return createAt(docsDir.path);
  }

  /// [dir] klasöründe kurulur (uygulama belgeler klasörü; testlerde geçici klasör).
  static Future<AppServices> createAt(String dir) async {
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
    return AppServices._(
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
    );
  }

  // ------------------------------------------------------------- modeller

  bool get speechReady => tts != null && stt != null;
  bool get aiReady => llm != null;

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
    );
    stt = SttService(m, threads: profile.asrThreads, releaseAfterUse: profile.lowMemory);

    final llmCrashes = loadGuard.crashes(LlamaLlmEngine.guardName);
    llmSuspended = m.hasLlm && llmCrashes >= 2;
    if (llmSuspended) {
      modelWarning = 'Dil modeli yüklenirken uygulama $llmCrashes kez kapandı; telefonun belleği yetmiyor olabilir. '
          'Sorular şimdilik yapay zeka olmadan, kitaplardan arayarak cevaplanıyor. '
          'Ayarlar > Yapay zeka > "Dil modelini yeniden dene".';
    } else if (llmCrashes == 1) {
      modelWarning = 'Dil modeli geçen sefer yüklenirken uygulama kapandı. Yeniden denenecek; '
          'tekrar olursa yapay zeka kapatılır, kitap araması çalışmaya devam eder.';
    }
    if (m.hasLlm && !llmSuspended) {
      // 4B "güçlü" model 8 GB altı telefonda belleği zorlar: uyar (yine de dene).
      try {
        final gb = File(m.llmModel).lengthSync() / (1024 * 1024 * 1024);
        if (gb > 2.0 && profile.totalRamMb > 0 && profile.totalRamMb < 7 * 1024) {
          modelWarning = 'Kurulu dil modeli (${m.llmName}) bu telefonun belleği için büyük; yavaşlık veya kapanma '
              'olursa paketi "dengeli" seçeneğiyle yeniden hazırla.';
        }
      } catch (_) {}
      llm = LlamaLlmEngine(
        modelPath: m.llmModel,
        displayName: m.llmName,
        contextSize: profile.lowMemory ? 2048 : m.llmContext,
        threads: profile.llmThreads,
        guard: loadGuard,
      );
    }
    answerer.llm = llm;
    solver.llm = llm;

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
      );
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
