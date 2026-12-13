import 'dart:io';

import 'package:camera/camera.dart' show CameraDescription;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../app_services.dart';
import '../audio/audio_devices.dart';
import '../audio/stt_service.dart';
import '../camera/camera_source.dart';
import '../camera/phone_camera_source.dart';
import '../camera/uvc_camera_source.dart';
import '../core/app_log.dart';
import '../core/edition.dart';
import '../core/exam_timer.dart';
import '../core/system_channel.dart';
import '../rag/answerer.dart';
import '../rag/cloud_engines.dart';
import '../rag/local_mode.dart' show localModeLabels;
import '../rag/sure_vote.dart';
import '../settings/settings_store.dart';
import '../sinav/exam_flow.dart';
import '../sinav/exam_say.dart';
import '../sinav/shortcuts.dart';
import 'camera_screen.dart';
import 'engines_screen.dart';
import 'library_section.dart';
import 'model_test_screen.dart';
import 'setup_screen.dart';
import 'sources_screen.dart';
import 'widgets.dart';
import 'app_guard.dart';
import 'shell_nav.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<MicOption> _inputs = const [];
  List<SpeakerOption> _outputs = const [];
  List<CameraDescription> _phoneCams = const [];
  final _urlCtrl = TextEditingController();
  final _uidCtrl = TextEditingController();
  final _camPassCtrl = TextEditingController();
  final _camIpCtrl = TextEditingController();
  final _cloudCtrl = TextEditingController();
  bool _testingMic = false;

  /// Açık olan ayar başlığı (aynı anda yalnız biri açıktır; hepsi kapalı gelir).
  String? _open;

  AppServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    _urlCtrl.text = s.settings.camera.url ?? '';
    _uidCtrl.text = s.settings.camera.uid ?? '';
    _camPassCtrl.text = s.settings.camera.password ?? '';
    _camIpCtrl.text = s.settings.camera.cameraIp ?? '';
    _cloudCtrl.text = s.settings.cloudUrl;
    if (s.models == null) _open = 'Model paketi'; // ana ekrandaki uyarıdan gelen kullanıcı kurulumu hemen görsün
    _loadDevices();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _uidCtrl.dispose();
    _camPassCtrl.dispose();
    _camIpCtrl.dispose();
    _cloudCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDevices() async {
    List<MicOption> inputs = const [];
    List<SpeakerOption> outputs = const [];
    List<CameraDescription> cams = const [];
    try {
      inputs = await s.audioDevices.listInputs();
    } catch (_) {}
    outputs = await s.audioDevices.listOutputs();
    try {
      cams = await PhoneCameraSource.list();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _inputs = inputs;
      _outputs = outputs;
      _phoneCams = cams;
    });
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  // ------------------------------------------------------------ testler

  Future<void> _testOutput() async {
    final tts = s.tts;
    if (tts == null) {
      _snack(s.modelProblem ?? 'Seslendirme için model paketi gerekli.');
      return;
    }
    try {
      await tts.speak('Merhaba! Ses bu çıkıştan geliyor. Okuma hızı uygunsa böyle kalabilir.');
    } catch (e) {
      _snack('Seslendirme hatası: ${friendlyError(e)}');
    }
  }

  Future<void> _testMic() async {
    final stt = s.stt;
    if (stt == null) {
      _snack(s.modelProblem ?? 'Konuşma tanıma için model paketi gerekli.');
      return;
    }
    await s.stopSpeaking();
    setState(() => _testingMic = true);
    final mic = await s.resolveMic();
    final r = await stt.listenOnce(device: mic?.device);
    if (!mounted) return;
    setState(() => _testingMic = false);
    final micName = mic?.label ?? 'Telefonun mikrofonu';
    final msg = switch (r.outcome) {
      SttOutcome.text => '$micName duydu: "${r.text}"',
      SttOutcome.noSpeech => '$micName ses algılamadı.',
      SttOutcome.error => r.text,
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mikrofon testi'),
        content: Text(msg),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tamam'))],
      ),
    );
  }

  // ------------------------------------------------------------ arayüz

  /// Eski kayıtları sil: önce kaç kayıt silineceği sorulur.
  Future<void> _cleanup(String window, String title) async {
    final flow = ExamFlow(widget.services);
    try {
      final count = (await flow.cleanupFolders(window)).length;
      if (!mounted) return;
      if (count == 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(cleanupQuestion(0))));
        return;
      }
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(cleanupQuestion(count)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
          ],
        ),
      );
      if (yes != true || !mounted) return;
      final done = ExamFlow.anyBusy ? null : await flow.cleanup(window);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done == null ? sayCleanupBusy : cleanupResult(done))));
    } finally {
      flow.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = s.settings;
    final cam = st.camera;
    final micKnown = _inputs.any((i) => i.id == st.micId);
    final outKnown = _outputs.any((o) => o.key == st.outputKey);
    final error = TextStyle(color: Theme.of(context).colorScheme.error);

    return Scaffold(
      appBar: AppBar(
        leading: ShellNav.leadingOf(context),
        title: const Text('Ayarlar'),
        actions: [IconButton(tooltip: 'Cihazları yenile', onPressed: _loadDevices, icon: const Icon(Icons.refresh))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: _grouped([
          // ------------------------------------------------ Yapay zeka (bütün firmalar ve telefondaki model tek yerde)
          const _Header('Yapay zeka', icon: Icons.auto_awesome_outlined,
              subtitle: 'Firmalar, modeller, anahtarlar; telefondaki internetsiz model'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('İnternetteki yapay zekayı kullan (önerilir)'),
            subtitle: const Text('Açıkken sorular, aşağıda işaretlediğin firmaların modellerine gider '
                '(Gemini, Claude, ChatGPT, Modal). Kapalıyken ya da internet yokken telefondaki model cevaplar.'),
            value: st.cloudEnabled,
            onChanged: (v) async {
              await st.setCloudEnabled(v);
              if (mounted) setState(() {});
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.hub_outlined),
            title: const Text('Yapay zeka firmaları ve modelleri'),
            subtitle: Text(_enginesSummary(st)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => EnginesScreen(services: s)));
              if (mounted) setState(() {});
            },
          ),
          if (st.cloudEnabled)
            TextField(
              controller: _cloudCtrl,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Kitap sunucusu adresi (Modal, isteğe bağlı)',
                hintText: 'https://…-sor.modal.run',
                helperText: 'Kitaplarından cevap veren kendi Modal sunucun. Hiçbir model işaretli değilse sorular buraya gider.',
                helperMaxLines: 3,
              ),
              onChanged: (v) => st.setCloudUrl(v),
            ),
          const _Sub('Telefondaki model (internetsiz)'),
          if (s.aiReady) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Yapay zeka açıklasın'),
              subtitle: const Text('Kapalıysa cevap yalnızca belgeden alıntıdır (en hızlı, en az pil).'),
              value: st.aiAnswers,
              onChanged: (v) async {
                await st.setAiAnswers(v);
                if (mounted) setState(() {});
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Belgede yoksa genel bilgiyle cevapla'),
              subtitle: const Text('Bu cevaplar "Genel bilgi · belgede yok" diye işaretlenir; kontrol etmen önerilir.'),
              value: st.generalKnowledge,
              onChanged: st.aiAnswers
                  ? (v) async {
                      await st.setGeneralKnowledge(v);
                      if (mounted) setState(() {});
                    }
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hızlı çözüm'),
              subtitle: Text(s.largeLlm
                  ? 'Test sorularını konu notu, çözümlü örnek ve ikinci kontrol turu olmadan çözer: cevap yaklaşık '
                      '2,5 kat hızlı gelir. Denemede doğruluk %90\'dan %83\'e indi.'
                  : 'Bu telefondaki model için önerilir: kısa yönergeyle hem daha hızlı hem daha isabetli çözer. '
                      'Kapatılırsa konu notları ve çözümlü örnekler de verilir (yavaşlar).'),
              value: s.fastSolve,
              onChanged: st.aiAnswers
                  ? (v) async {
                      await st.setFastSolve(v);
                      s.applySolveMode();
                      if (mounted) setState(() {});
                    }
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Soru çözerken derin düşün'),
              subtitle: const Text('Test sorularında model önce düşünür, sonra seçenekleri değerlendirir. '
                  'Zor sorularda daha doğru; ama cevap 2-4 kat geç gelir ve pil daha çok harcanır.'),
              value: st.deepThinking,
              onChanged: st.aiAnswers
                  ? (v) async {
                      await st.setDeepThinking(v);
                      if (mounted) setState(() {});
                    }
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Yalnız emin olduklarını cevapla'),
              subtitle: Text('Test sorusu şıkların yerleri kaydırılarak ${st.localSureRuns} kez çözülür; en az ${st.localSureAgree} '
                  'çözümde aynı şık çıkmazsa "Emin değilim" denir ve soru bırakılır. Küçük model yanlış cevapta da emin konuşur; '
                  'bu ayar güveni dışarıdan ölçer. Cevap ${st.localSureRuns} kat geç gelir.'),
              value: st.localSureOnly,
              onChanged: st.aiAnswers
                  ? (v) async {
                      await st.setLocalSureOnly(v);
                      if (mounted) setState(() {});
                    }
                  : null,
            ),
            if (st.localSureOnly)
              DropdownButton<(int, int)>(
                value: sureChoices.contains((st.localSureRuns, st.localSureAgree)) ? (st.localSureRuns, st.localSureAgree) : null,
                hint: Text('${st.localSureRuns} kez çöz, en az ${st.localSureAgree} tanesi aynıysa cevapla'),
                isExpanded: true,
                items: [for (final c in sureChoices) DropdownMenuItem(value: c, child: Text(sureChoiceLabel(c)))],
                onChanged: (c) async {
                  if (c == null) return;
                  await st.setLocalSure(c.$1, c.$2);
                  if (mounted) setState(() {});
                },
              ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Yerel yapay zekayı sına'),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ModelTestScreen(services: s)));
                if (mounted) setState(() {});
              },
            ),
            Text(
              st.localTestSummary.isEmpty
                  ? 'Cevabı bilinen sorularla (programın özgün soruları ve kendi soru dosyaların) kaçını doğru bildiğini ölçer; '
                      '"Yalnız emin olduklarını cevapla" için uygun ayarı önerir.'
                  : 'Son sınama: ${st.localTestSummary}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            const Text('Cevap uzunluğu'),
            const SizedBox(height: 6),
            SegmentedButton<AnswerLength>(
              segments: [
                for (final l in AnswerLength.values) ButtonSegment<AnswerLength>(value: l, label: Text(l.label)),
              ],
              selected: {st.answerLength},
              showSelectedIcon: false,
              onSelectionChanged: (sel) async {
                await st.setAnswerLength(sel.first);
                if (mounted) setState(() {});
              },
            ),
            const SizedBox(height: 8),
            Text('Telefon ısınırsa yapay zeka kendiliğinden alıntı moduna geçer ve soğuyunca geri döner.',
                style: Theme.of(context).textTheme.bodySmall),
          ] else if (!s.llmSuspended)
            const Text('Yapay zeka dil modeli kurulu değil. Aşağıdan model paketini kur.'),
          if (s.llmSuspended || s.embedSuspended) ...[
            const SizedBox(height: 8),
            Text(s.modelProblem ?? 'Bir model bellek yetmediği için kapatıldı.'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Dil modelini yeniden dene'),
              onPressed: () async {
                await s.retrySuspendedModels();
                if (mounted) setState(() {});
                _snack('Modeller bir sonraki soruda yeniden yüklenecek.');
              },
            ),
          ],

          // ------------------------------------------------ Sınav
          // Yalnız Eğitim sürümünde bu başlık "Soru Çöz" olur: yalnız eski Eğitim Asistanı'nın soru sorma biçimi ve kamera kalır
          const _Header(kSinav ? 'Sınav' : 'Soru Çöz', icon: Icons.fact_check_outlined,
              subtitle: kSinav ? 'Soru sorma biçimi, kamera, zamanlayıcı' : 'Soru sorma biçimi ve kamera'),
          const _Sub('Soru sorma biçimi'),
          SegmentedButton<String>(
            segments: const [
              // dar ekranda ad bölünmesin (gerekirse küçülür)
              ButtonSegment(value: 'sesli', icon: Icon(Icons.mic_none), label: FittedBox(fit: BoxFit.scaleDown, child: Text('Sesli', maxLines: 1))),
              ButtonSegment(
                  value: 'goruntulu',
                  icon: Icon(Icons.photo_camera_outlined),
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text('Görüntülü', maxLines: 1))),
              ButtonSegment(
                  value: 'hibrit', icon: Icon(Icons.auto_awesome_outlined), label: FittedBox(fit: BoxFit.scaleDown, child: Text('Hibrit', maxLines: 1))),
            ],
            selected: {st.interactionMode},
            showSelectedIcon: false,
            onSelectionChanged: (sel) async {
              await st.setInteractionMode(sel.first);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 4),
          Text('Sesli: mikrofonla sor, cevap sesli okunur. Görüntülü: soruyu kameraya göster, cevap sesli '
              'okunur. Hibrit: hem mikrofon hem kamera açık.', style: Theme.of(context).textTheme.bodySmall),
          if (kSinav) ...[
          const _Sub('Tarama (Sınav ana ekranı)'),
          _IntChoice(
            label: 'Tarama süresi (sn)',
            value: st.examScanSeconds,
            values: const [10, 20, 30, 45, 60, 75, 90, 120, 125, 150, 180, 240, 300],
            onChanged: (v) async {
              await st.setExamScanSeconds(v);
              if (mounted) setState(() {});
            },
          ),
          _IntChoice(
            label: 'Tek soru çekim süresi (sn)',
            value: st.examCaptureSeconds,
            values: const [3, 5, 8, 10, 15, 20, 30],
            onChanged: (v) async {
              await st.setExamCaptureSeconds(v);
              if (mounted) setState(() {});
            },
          ),
          _IntChoice(
            label: 'Saniyede seçilen kare',
            value: st.examScanRate,
            values: const [1, 2, 3, 4],
            onChanged: (v) async {
              await st.setExamScanRate(v);
              if (mounted) setState(() {});
            },
          ),
          _IntChoice(
            label: 'Yapay zekaya giden kare (saniyede 1 ya da 2)',
            value: st.examSentPerSecond,
            values: const [1, 2],
            onChanged: (v) async {
              await st.setExamSentPerSecond(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Benzer ve bulanık kareleri azalt'),
            value: st.examThinFrames,
            onChanged: (v) async {
              await st.setExamThinFrames(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cevapları sesli oku'),
            value: st.examReadAnswers,
            onChanged: (v) async {
              await st.setExamReadAnswers(v);
              if (mounted) setState(() {});
            },
          ),
          _SwitchRow('Cevabı Gemini sesiyle oku', 'Gemini anahtarı varsa cevaplar Gemini’nin sesiyle okunur; kısa anonslar telefonun sesiyle. '
              'Gemini sesi alınamazsa telefonun sesine geçilir.', st.examGeminiVoice, (v) async => st.setExamGeminiVoice(v), () => setState(() {})),
          _IntChoice(
            label: 'Cevaplar arası bekleme (sn)',
            value: st.examAnswerGap,
            values: const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
            onChanged: (v) async {
              await st.setExamAnswerGap(v);
              if (mounted) setState(() {});
            },
          ),
          _IntChoice(
            label: 'Bir modelin cevabı için bekleme (sn)',
            value: st.examWaitLimit,
            values: const [20, 30, 45, 60, 90, 120, 150, 180, 240, 300, 420, 600],
            onChanged: (v) async {
              await st.setExamWaitLimit(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Yüksek düşünme düzeyi (Gemini)'),
            subtitle: const Text('Açık: Gemini\'den en yüksek düşünme düzeyi istenir. Kapalı: modelin kendi varsayılanı.'),
            value: st.examThinking == 'high',
            onChanged: (v) async {
              await st.setExamThinking(v ? 'high' : 'auto');
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Görüntüyü yüksek çözünürlükte oku (Gemini)'),
            value: st.examHighResolution,
            onChanged: (v) async {
              await st.setExamHighResolution(v);
              if (mounted) setState(() {});
            },
          ),
          _SwitchRow('Çözüm kurallarını gönder', 'Her isteğe nasıl çözüleceğini anlatan kurallar da eklenir (genel dikkat, sayısal, sözel, İngilizce, '
              'alan bilgisi). Cevap biçimi değişmez.', st.examSolveRules, (v) async => st.setExamSolveRules(v), () => setState(() {})),
          _IntChoice(
            label: 'PDF: istek başına sayfa',
            value: st.examPdfPages,
            values: const [1, 2, 3, 4, 5, 6, 8, 10, 15, 20],
            onChanged: (v) async {
              await st.setExamPdfPages(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sesli komutlar'),
            subtitle: const Text('Sınav ekranı açıkken: “taramayı başlat”, “durdur”, “PDF gönder”, “tekrar oku”, '
                '“yeni test”, “durum”. Konuşma tanıma için model paketi kurulu olmalı.'),
            value: st.examVoiceCommands,
            onChanged: (v) async {
              await st.setExamVoiceCommands(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tek soru çekiminde sesle konumlandırma'),
            subtitle: const Text('Açıkken “Soruyu çek” denince önce kadraj sesle tarif edilir: görüntü saniyede dört kez ölçülür; “Biraz sola.”, '
                '“Uzaklaşın.”, “Bulanık, sabit tutun.”, “Parlama. Kamerayı eğin.” gibi kısa cümlelerle yönlendirilirsiniz. Konum uygun kalınca '
                '“Çekiyorum, kamerayı sabit tutun.” denir ve çekim kendiliğinden başlar. En çok 30 saniye; ayarlanamazsa yine de çekilir. '
                'Yazı tanıma gerekmez. Sesle: “konumlandırmayı aç / kapat”, “kadraj kontrolü”.'),
            value: st.examGuidance,
            onChanged: (v) async {
              await st.setExamGuidance(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Taramada süre anonsu ve sayfa denetimi'),
            subtitle: const Text('Açıkken her 10 saniyede geçen süre söylenir. Her 30 saniyenin (bir sayfalık tarama) sonunda o sayfanın '
                'görüntülerine bakılır: iyiyse “Birinci sayfa tamam. Sonraki sayfaya geçin.” denir; kötüyse nedeni söylenir ve o sayfa '
                'için bir kez 30 saniye daha verilir. Kapalıyken yalnız kalan süre 30 ve 10 saniyede söylenir.'),
            value: st.examSeriesGuidance,
            onChanged: (v) async {
              await st.setExamSeriesGuidance(v);
              if (mounted) setState(() {});
            },
          ),
          const _Sub('Sesle konumlandırmanın ayrıntıları'),
          _SwitchRow('Konumlandırma ve çekim cümlelerini söyle', 'Kapalıyken konumlandırma sessiz çalışır (uygun olunca yine çeker).',
              st.examGuidanceVoice, (v) async => st.setExamGuidanceVoice(v), () => setState(() {})),
          _SwitchRow('Kamera ve gönderim durumunu da söyle', '“Kamera görüntüsü kesildi”, kamera pili uyarısı gibi haberler.',
              st.examStatusNotices, (v) async => st.setExamStatusNotices(v), () => setState(() {})),
          _LabeledChoice<int>('Netlik isteği', st.examGuidanceSharpness, const {0: 'Düşük', 1: 'Orta', 2: 'Yüksek'}, (v) async {
            await st.setExamGuidanceSharpness(v);
            if (mounted) setState(() {});
          }),
          _SwitchRow('Parlama uyarısı', null, st.examGuidanceGlare, (v) async => st.setExamGuidanceGlare(v), () => setState(() {})),
          _SwitchRow('Kadrajı tarif et', '“Tek sayfa görünüyor, sol tarafı kesik.”, “İki sayfa görünüyor…” gibi.', st.examGuidanceDescribe,
              (v) async => st.setExamGuidanceDescribe(v), () => setState(() {})),
          _SwitchRow('Kâğıdın kenarlarını da algıla', 'Tarife “kenarlarıyla birlikte tam sığıyor”, “sayfanın alt kenarı kadrajın dışında” eklenir.',
              st.examGuidancePageEdges, (v) async => st.setExamGuidancePageEdges(v), () => setState(() {})),
          _SwitchRow('Tek soru çekiminde saniyeleri sesli say', null, st.examCountdown, (v) async => st.setExamCountdown(v), () => setState(() {})),
          _SwitchRow('Son fotoğrafı ana ekranda gösterme', 'Açıkken Sınav ekranında kameranın en son çektiği sayfanın küçük resmi gösterilmez (eskisi de silinir).',
              st.examLastShotOff, (v) async => st.setExamLastShotOff(v), () => setState(() {})),
          _SwitchRow('Soru videosunu da gönder', 'Tek soru çekiminde saniyede iki karelik kısa video da Gemini\'ye gider (sığarsa). Sesle: “videoyu gönder / gönderme”, “video süresini sekiz saniye yap”.',
              st.examVideoToGemini, (v) async => st.setExamVideoToGemini(v), () => setState(() {})),
          _SwitchRow('Büyük dosyayı Gemini\'ye yükle', '3 MB\'tan büyük görüntüler PDF olarak yüklenir (kapalıyken isteğin içinde gider).', st.examLargeUpload,
              (v) async => st.setExamLargeUpload(v), () => setState(() {})),
          _SwitchRow('Taramada hareket takibi', '“Kamera hızlı kaydırıldı”, “kamera az kaydırıldı” uyarıları.', st.examMotionTracking,
              (v) async => st.setExamMotionTracking(v), () => setState(() {})),
          _SwitchRow('Taramada sık yazı okuma', 'Sayfa denetimi açıkken yazı tanıma saniyede iki kez çalışır (kapalıyken bir kez).',
              st.examAccurateReading, (v) async => st.setExamAccurateReading(v), () => setState(() {})),
          const _Sub('Görüntü'),
          _LabeledChoice<int>('Kadraj', st.examGuidanceFrame, const {0: 'Yatay', 1: 'Dikey (görüntü 90° çevrilir)'}, (v) async {
            await st.setExamGuidanceFrame(v);
            if (mounted) setState(() {});
          }),
          _LabeledChoice<String>(
              'Görüntü yönü', st.examImageOrientation, const {'normal': 'Normal', 'right90': '90° sağa', 'left90': '90° sola', 'rotate180': '180°'},
              (v) async {
            await st.setExamImageOrientation(v);
            if (mounted) setState(() {});
          }),
          _SwitchRow('Yazının yönünü kendiliğinden bul', 'Yan ya da ters duran sayfa PDF\'e dik girer (yazı tanıma gerekir).', st.examAutoOrientation,
              (v) async => st.setExamAutoOrientation(v), () => setState(() {})),
          _LabeledChoice<int>('Fotoğraf iyileştirme', st.examEnhancement, const {0: 'Kapalı', 1: 'Hafif', 2: 'Güçlü'}, (v) async {
            await st.setExamEnhancement(v);
            if (mounted) setState(() {});
          }),
          _SwitchRow('Eğik sayfayı düzelt', 'Kâğıt güvenle bulunursa dikdörtgene çevrilir.', st.examDeskew, (v) async => st.setExamDeskew(v),
              () => setState(() {})),
          _LabeledChoice<double>('Büyütme', st.examUpscale, {1.0: 'Yok', 1.5: '1,5 kat', 2.0: '2 kat'}, (v) async {
            await st.setExamUpscale(v);
            if (mounted) setState(() {});
          }),
          _LabeledChoice<String>('Kameranın saat yazısı', st.examTimestampMode, const {'blur': 'Bulanıklaştır', 'crop': 'Bandıyla kes', 'keep': 'Bırak'},
              (v) async {
            await st.setExamTimestampMode(v);
            if (mounted) setState(() {});
          }),
          _LabeledChoice<double>('JPEG kalitesi', st.examJpegQuality, {0.5: '0,50', 0.7: '0,70', 0.85: '0,85', 0.92: '0,92', 0.95: '0,95'},
              (v) async {
            await st.setExamJpegQuality(v);
            if (mounted) setState(() {});
          }),
          const _Sub('Otomatik tarama'),
          _IntChoice(
            label: 'Sınavın soru sayısı (0: belirtilmedi)',
            value: st.examAutoQuestionCount,
            values: const [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60, 70, 75, 80, 90, 100, 120, 150, 200, 250, 300],
            onChanged: (v) async {
              await st.setExamAutoQuestionCount(v);
              if (mounted) setState(() {});
            },
          ),
          _IntChoice(
            label: 'Başlangıç sorusu',
            value: st.examAutoFirstNumber,
            values: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 16, 21, 26, 31, 41, 51, 61, 76, 81, 101],
            onChanged: (v) async {
              await st.setExamAutoFirstNumber(v);
              if (mounted) setState(() {});
            },
          ),
          _timeSwitch(
            'Kamera açılış saati kullan',
            st.examAutoOpenEnabled,
            st.examAutoOpenMinutes,
            (v) => st.setExamAutoOpenEnabled(v),
            (m) => st.setExamAutoOpenMinutes(m),
          ),
          _timeSwitch(
            'En geç başlama saati kullan',
            st.examAutoLatestEnabled,
            st.examAutoLatestMinutes,
            (v) => st.setExamAutoLatestEnabled(v),
            (m) => st.setExamAutoLatestMinutes(m),
          ),
          const Text(
            'Sınav ana ekranındaki “Otomatik tarama” düğmesine (ya da “otomatik başlat” komutuna) basınca program “Kameranın başlaması '
            'için lütfen 1. soruyu okutunuz” der (açılış saati kullanılıyorsa o saati bekler). İlk tarama şu üç yoldan hangisi önce '
            'gelirse onunla başlar: kamera başlangıç sorusunu görür (“1. soru görüldü”, beşten geri sayım); en geç başlama saati gelir '
            '(on beşten geri sayım); ya da “Başla” dersin. Sonra taramalar sırayla sürer: cevaplar okununca sıradaki soru istenir; soru '
            'görülünce, en geç 45 saniye sonra başlar. Okunamayan soru yalnız hatırlatılır (“Eksik sorular: 7 ve 12”); son soru '
            'cevaplandığında eksik varsa okutman için 2 dakika verilir. Soru sayısına ulaşılınca cevaplar baştan okunur ve sınav '
            'tamamlanır. Bölümler açıksa soru sayısı oradan alınır ve bölüm sonunda sonraki bölüme kendiliğinden geçilir.',
          ),
          const _Sub('Soruyu sesle okuma'),
          const Text('Sınav ekranındaki “Soruyu sesle oku” düğmesi ya da “Soru oku” komutuyla soru sesli okunur; bitince “Cevapla” denir. '
              'Okuma “Ortak paragraf” diye başlarsa paragraf kaydedilir, hangi sorulara ait olduğu sorulur.'),
          SwitchListTile(
            key: const Key('examDictationAudio'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Sesle okunan soruda ses kaydını da gönder'),
            subtitle: const Text('Okunan sorunun yazıya dökülmüş hâli her zaman gider. Bu ayar açıkken ve Sınav için yalnız Gemini seçiliyken '
                'ses kaydı da gider (asıl kaynak odur; yazıya dökme hataları cevabı bozmaz).'),
            value: st.examDictationAudio,
            onChanged: (v) async {
              await st.setExamDictationAudio(v);
              if (mounted) setState(() {});
            },
          ),
          _SwitchRow('Numara okunmazsa sor', 'Okunan soruda numara yoksa “Lütfen okuduğunuz sorunun numarasını söyleyin.” denir; “sıradaki” derseniz sıradaki numara verilir.',
              st.examAskMissingNumber, (v) async => st.setExamAskMissingNumber(v), () => setState(() {})),
          _SwitchRow('Cevaptan sonra sonraki soruyu iste', 'Cevap okununca “Lütfen sonraki soruyu okuyun.” denir ve hemen dinlenir (“Soru oku” demeniz gerekmez).',
              st.examAskNextQuestion, (v) async => st.setExamAskNextQuestion(v), () => setState(() {})),
          _SwitchRow('Kesintiden sonra akıllı devam', 'Okuma yarıda kesilirse (mikrofon, arama) en son okuduğunuz cümle söylenir, oradan devam edersiniz; metinler birleştirilir.',
              st.examSmartResume, (v) async => st.setExamSmartResume(v), () => setState(() {})),
          _SwitchRow('İngilizce dikte de yap', 'Okunan soru İngilizce tanıyıcıdan da geçer, iki metin birlikte gider (İngilizce sorularda daha doğru). “Son cümleyi sil” derseniz son söylediğiniz silinir.',
              st.examEnglishDictation, (v) async => st.setExamEnglishDictation(v), () => setState(() {})),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Soru okunurken sessizlik sınırı'),
            subtitle: Text('“Cevapla” denmese de ${st.examDictationSilence} saniye sessizlik olursa okuma bitmiş sayılır.'),
            trailing: DropdownButton<int>(
              value: st.examDictationSilence,
              items: [
                for (final v in {5, 10, 15, 20, 30, 45, 60, st.examDictationSilence}.toList()..sort())
                  DropdownMenuItem(value: v, child: Text('$v sn')),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await st.setExamDictationSilence(v);
                if (mounted) setState(() {});
              },
            ),
          ),
          const _Sub('Okuma komutları'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Testi bitirince cevapları oku'),
            subtitle: const Text('“Testi bitir” onaylanınca cevaplar yalnız soru numarası ve şıkla okunur; sonra “Devam, Tekrar ya da '
                'Bitir” sorulur. Kapalıyken onaydan sonra test doğrudan biter.'),
            value: st.examReadAtEnd,
            onChanged: (v) async {
              await st.setExamReadAtEnd(v);
              if (mounted) setState(() {});
            },
          ),
          _IntChoice(
            label: 'Tekrarda cevaplar arası boşluk (sn)',
            value: st.examReplayGap,
            values: const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
            onChanged: (v) async {
              await st.setExamReplayGap(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Yapay zeka beklerken bilgi ver'),
            subtitle: const Text('Gönderilince “Soru başarıyla alınıp yapay zekaya gönderildi, cevap bekleniyor” denir; cevap uzarsa '
                '15 saniyede bir “Cevap bekleniyor” denir.'),
            value: st.examSpokenProgress,
            onChanged: (v) async {
              await st.setExamSpokenProgress(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Boşluklarda kısa bilgi ver'),
            subtitle: const Text('Program sessiz bir işle meşgulken “Sistem kontrol ediliyor, lütfen bekleyin” der.'),
            value: st.examGapNarration,
            onChanged: (v) async {
              await st.setExamGapNarration(v);
              if (mounted) setState(() {});
            },
          ),
          if (st.examGapNarration)
            _IntChoice(
              label: 'Meşgulken bilgi aralığı (sn)',
              value: st.examGapNarrationSeconds,
              values: const [5, 10, 15, 20, 25, 30],
              onChanged: (v) async {
                await st.setExamGapNarrationSeconds(v);
                if (mounted) setState(() {});
              },
            ),
          _SwitchRow('Anında tespit', 'Sınav sürerken internet kopunca hemen söylenir, dönünce haber verilir (kısa kesintide “Hazır. Son soruyu '
              'tekrar oku.”).', st.examInstantDetection, (v) async => st.setExamInstantDetection(v), () => setState(() {})),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Uyarıları sesli söyle'),
            subtitle: const Text('Ekrana yazılan uyarılar sesli de söylenir.'),
            value: st.examSpokenWarnings,
            onChanged: (v) async {
              await st.setExamSpokenWarnings(v);
              if (mounted) setState(() {});
            },
          ),
          const _Sub('Sınav bölümleri'),
          for (var i = 0; i < 4; i++)
            Row(
              children: [
                Expanded(
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${i + 1}. bölüm'),
                    value: st.examSectionOn(i),
                    onChanged: (v) async {
                      await st.setExamSectionOn(i, v);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                if (st.examSectionOn(i))
                  SizedBox(
                    width: 150,
                    child: _IntChoice(
                      label: 'Soru',
                      value: st.examSectionCount(i),
                      values: const [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60, 70, 75, 80, 90, 100],
                      onChanged: (v) async {
                        await st.setExamSectionCount(i, v);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
              ],
            ),
          const Text(
            'Sınavda sayısal, sözel gibi ayrı bölümler varsa burada aç ve soru sayısını seç (0: sınır 100). Etkin bölümler sırayla '
            'çalışır; her bölümün cevapları ayrı klasöre (bolum_1, bolum_2…) kaydedilir. Bölüm bitince “Bölümü tamamla” de: '
            'cevaplar okunur, cevapsız sorular söylenir ve yeni bölüme geçilip geçilmeyeceği sorulur. Bölümün soru sayısından '
            'büyük numaralı cevap kaydedilmez. Bölüm ayarı yeni başlayan sınava uygulanır.',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Soruları verilen kaynaklara göre cevapla'),
            subtitle: const Text('Gemini soruları yüklediğiniz kitaplara ve notlara bakarak cevaplar. Kapalıyken program kaynaksız çalışır.'),
            value: st.examUseSources,
            onChanged: (v) async {
              await st.setExamUseSources(v);
              if (mounted) setState(() {});
            },
          ),
          if (st.examUseSources) ...[
            _IntChoice(
              label: 'Kullanılacak bölüm kaynağı (0: yalnız ortak)',
              value: st.examSourceSection,
              values: const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20],
              onChanged: (v) async {
                await st.setExamSourceSection(v);
                if (mounted) setState(() {});
              },
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Kaynakları yönet'),
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SourcesScreen(services: s))),
              ),
            ),
          ],
          TextFormField(
            initialValue: st.examExtraInstruction,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Ek talimat (isteğe bağlı)',
              helperText: 'Program kendi talimatını zaten gönderir; buraya yazdığın metin ona eklenir.',
              helperMaxLines: 2,
            ),
            onChanged: (v) => st.setExamExtraInstruction(v),
          ),
          ],
          const _Sub('Kamera'),
          DropdownButton<CameraKind>(
            isExpanded: true,
            value: cam.kind,
            items: [
              for (final k in CameraKind.values)
                DropdownMenuItem<CameraKind>(
                  value: k,
                  enabled: _kindAvailable(k),
                  child: Text(_kindAvailable(k) ? k.label : '${k.label} (bu cihazda yok)'),
                ),
            ],
            onChanged: (k) async {
              if (k == null) return;
              await st.setCamera(CameraSourceConfig(
                kind: k,
                url: _urlCtrl.text.trim(),
                uid: cam.uid,
                password: cam.password,
                cameraIp: cam.cameraIp,
                highQuality: cam.highQuality,
                streamOverride: cam.streamOverride,
              ));
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 8),
          if (cam.kind == CameraKind.dahili)
            DropdownButton<String?>(
              isExpanded: true,
              value: _phoneCams.any((c) => c.name == cam.phoneCameraName) ? cam.phoneCameraName : null,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Arka kamera (varsayılan)')),
                for (final c in _phoneCams)
                  DropdownMenuItem<String?>(
                    value: c.name,
                    child: Text(PhoneCameraSource.describe(c), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (name) async {
                await st.setCamera(CameraSourceConfig(
                  kind: CameraKind.dahili,
                  phoneCameraName: name,
                  url: cam.url,
                  uid: cam.uid,
                  password: cam.password,
                  cameraIp: cam.cameraIp,
                  highQuality: cam.highQuality,
                  streamOverride: cam.streamOverride,
                ));
                if (mounted) setState(() {});
              },
            ),
          if (cam.kind == CameraKind.usb)
            const Text('USB-C (OTG) ile UVC uyumlu bir kamera tak. İlk açılışta USB izni istenir.'),
          if (cam.kind == CameraKind.rtsp || cam.kind == CameraKind.httpJpeg) ...[
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: cam.kind == CameraKind.rtsp ? 'RTSP adresi' : 'Tek kare (JPEG) adresi',
                hintText: cam.kind == CameraKind.rtsp ? 'rtsp://192.168.1.50:554/stream1' : 'http://192.168.4.1/capture',
              ),
              onSubmitted: (v) async {
                await st.setCamera(st.camera.copyWith(url: v.trim()));
                if (mounted) setState(() {});
              },
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Bluetooth ile eşleşen kameralarda görüntü genellikle kameranın kendi Wi-Fi ağından gelir. '
                  'Telefonu kameranın Wi-Fi\'sine bağla ve üreticinin RTSP veya JPEG adresini gir. İnternet gerekmez.'),
            ),
          ],
          if (cam.kind == CameraKind.lookcam) ...[
            TextField(
              controller: _uidCtrl,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Kamera kimliği (UID)',
                hintText: 'GHBB-123456-ABCDE',
                helperText: 'Kameranın üstündeki etikette ya da LookCam uygulamasında yazar.',
              ),
              onChanged: (v) => st.setCamera(st.camera.copyWith(uid: v.trim())),
            ),
            TextField(
              controller: _camPassCtrl,
              autocorrect: false,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kamera parolası', helperText: 'Boş bırakırsan 123456 kullanılır.'),
              onChanged: (v) => st.setCamera(st.camera.copyWith(password: v.trim())),
            ),
            TextField(
              controller: _camIpCtrl,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Kamera adresi (isteğe bağlı)',
                hintText: '192.168.100.1',
                helperText: 'Boş bırakırsan program kamerayı ağda kendisi bulur.',
              ),
              onChanged: (v) => st.setCamera(st.camera.copyWith(cameraIp: v.trim())),
            ),
            DropdownButton<bool>(
              isExpanded: true,
              value: cam.highQuality,
              items: const [
                DropdownMenuItem<bool>(value: true, child: Text('Görüntü: yüksek (1920×1080)')),
                DropdownMenuItem<bool>(value: false, child: Text('Görüntü: düşük (640×360)')),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await st.setCamera(st.camera.copyWith(highQuality: v));
                if (mounted) setState(() {});
              },
            ),
            _LabeledChoice<int>('Çekim akışı (deneme)', cam.streamOverride,
                const {0: 'Otomatik (şimdiki gibi)', 1: 'Akış 1 – ana (1920×1080)', 2: 'Akış 2 – alt (640×360)', 3: 'Akış 3 – bilinmiyor, denenecek'},
                (v) async {
              await st.setCamera(st.camera.copyWith(streamOverride: v));
              if (mounted) setState(() {});
            }),
            const Text('“Otomatik” bırakırsanız hiçbir şey değişmez. 1, 2 ya da 3 seçerseniz kamera o akışla açılır; görüntü ayarı o zaman yok sayılır. '
                'Düşük çözünürlüklü akışlarda soru yazısı okunmayabilir: yalnız deneme içindir, deneme bitince “Otomatik”e dönün.'),
            if (kSinav)
            _IntChoice(
              label: 'Kamera kapalıysa kontrol aralığı (dk)',
              value: st.examCameraCheckMinutes,
              values: const [1, 2, 3, 5, 10, 15, 30, 60],
              onChanged: (v) async {
                await st.setExamCameraCheckMinutes(v);
                if (mounted) setState(() {});
              },
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Önce telefonun Wi-Fi ayarlarından kameranın kendi ağına bağlan (internet yok uyarısı çıkarsa '
                  '"bağlı kal" de). iPhone ilk bağlantıda "yerel ağdaki cihazları bulma" izni ister: izin ver.'),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.videocam_outlined),
            label: const Text('Kamerayı dene'),
            onPressed: () async {
              if (cam.kind == CameraKind.rtsp || cam.kind == CameraKind.httpJpeg) {
                await st.setCamera(st.camera.copyWith(url: _urlCtrl.text.trim()));
              }
              if (!context.mounted) return;
              await Navigator.push(context, MaterialPageRoute<String>(builder: (_) => CameraScreen(services: s)));
            },
          ),
          if (kSinav) ...[
          const _Sub('Kestirmeler (iPhone)'),
          if (!Platform.isIOS)
            Text(
              'Samsung\'da kestirme gerekmez: kamera Wi-Fi\'ye bağlıyken internet hücreselden gelir (program ağı kendisi ayarlar). '
              'iPhone\'da program Kestirmeler uygulamasındaki kestirmeleri adıyla çalıştırarak kopan bağlantıları onarır.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            Text(
              'Program, Kestirmeler uygulamasındaki kestirmeleri adıyla çalıştırarak kopan bağlantıyı onarır: kameraya ulaşılamazsa Wi-Fi '
              'onarımı (iki onarımdan sonra bağlantı sıfırlama), internet koparsa hücresel veri. Boş bırakılan adım kapalıdır. '
              'Kestirmelerin kurulumu KURULUM.md\'de. Sesle: “kamera bağlantısını onar”, “interneti onar”, “bluetooth\'u yenile”, '
              '“bağlantıları sıfırla”, “kulaklığı düzelt”.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            _SwitchRow(
                'Bağlantılar hep açık',
                'Telefon kameranın Wi-Fi\'sinde kalır, internet hücreselden gelir; kestirmeler yalnız kopan bağlantıyı onarır. Kapalıysa eski '
                    'düzen: her çekimden önce “Kameraya Geç”, sonra “Hücresel Veri”.',
                st.examStayOnWifi,
                (v) async => st.setExamStayOnWifi(v),
                () => setState(() {})),
            for (final step in shortcutOrder)
              if (st.examStayOnWifi ? step != 'camera' && step != 'internet' : true)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('kestirme-$step'),
                        initialValue: st.shortcutName(step),
                        autocorrect: false,
                        decoration: InputDecoration(labelText: shortcutTitles[step]),
                        onChanged: (v) => st.setShortcutName(step, v),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final (kind, message) = await ShortcutRunner(SystemChannel.runShortcut).run(st.shortcutName(step));
                        _snack(shortcutOutcomeText(kind, message));
                      },
                      child: const Text('Dene'),
                    ),
                  ],
                ),
          ],
          const _Sub('Zamanlayıcı'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Her gün belirlenen saatte Sınav bölümünü aç'),
            subtitle: const Text('Uygulama açıkken saat gelince Sınav bölümüne geçilir. Uygulama kapalıysa telefonun '
                'otomasyonu (iPhone: Kestirmeler > Otomasyon > Günün Saati > Uygulamayı Aç; Samsung: Modlar ve Rutinler > '
                'Uygulama aç) bu uygulamayı aynı saatte açsın: açılış doğrudan Sınav bölümüne gider.'),
            value: st.examTimerEnabled,
            onChanged: (v) async {
              await st.setExamTimerEnabled(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Saat gelince taramayı da başlat'),
            subtitle: const Text('Kamera görüntüsü geldiyse tarama kendiliğinden başlar.'),
            value: st.examTimerAutoscan,
            onChanged: (v) async {
              await st.setExamTimerAutoscan(v);
              if (mounted) setState(() {});
            },
          ),
          if (st.examTimerEnabled)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('Açılış saati'),
              subtitle: const Text('Seçtiğin saat bugün geçtiyse ilk açılış yarın olur.'),
              trailing: Text(ExamTimer.label(st.examTimerMinutes), style: Theme.of(context).textTheme.titleMedium),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: st.examTimerMinutes ~/ 60, minute: st.examTimerMinutes % 60),
                );
                if (picked == null) return;
                await st.setExamTimerMinutes(picked.hour * 60 + picked.minute);
                if (mounted) setState(() {});
              },
            ),

          ],

          // ------------------------------------------------ Eğitim (yalnız Sınav sürümünde: Soru Çöz'ün kütüphaneleri)
          const _Header(kEgitim ? 'Eğitim' : 'Kütüphaneler', icon: Icons.school_outlined,
              subtitle: kEgitim ? 'Açıklama ve hazır kütüphaneler' : 'Soru Çöz için hazır kütüphaneler'),
          if (kEgitim)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Öğrenme modunda otomatik açıkla'),
            subtitle: const Text('Açıkken, soruyu cevapladığında açıklama kendiliğinden gelir; '
                'kapalıyken "Açıkla" düğmesine basman gerekir.'),
            value: st.autoExplain,
            onChanged: (v) async {
              await st.setAutoExplain(v);
              if (mounted) setState(() {});
            },
          ),
          if (kEgitim) const _Sub('Kütüphaneler'),
          LibrarySection(services: s),

          // ------------------------------------------------ Ses
          const _Header('Ses', icon: Icons.headphones_outlined,
              subtitle: 'Mikrofon, hoparlör ya da kulaklık, sesli okuma'),
          const _Sub('Mikrofon'),
          DropdownButton<String?>(
            isExpanded: true,
            value: micKnown ? st.micId : null,
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Telefonun mikrofonu (varsayılan)')),
              for (final i in _inputs)
                DropdownMenuItem<String?>(
                  value: i.id,
                  child: Text('${i.label} · ${i.kind.label}', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) async {
              final opt = _inputs.where((i) => i.id == id).firstOrNull;
              await st.setMic(id, opt?.label);
              if (mounted) setState(() {});
            },
          ),
          if (st.micId != null && !micKnown)
            Text('Seçili mikrofon (${st.micLabel}) şu an takılı değil; telefonun mikrofonu kullanılıyor.', style: error),
          if (_inputs.where((i) => i.id == st.micId).firstOrNull?.kind == AudioDeviceKind.bluetooth)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Not: Bluetooth mikrofon açıkken kulaklık sesi telefon görüşmesi kalitesine düşebilir. '
                  'En iyi ses için telefonun mikrofonunu seçip Bluetooth kulaklığı yalnızca dinlemek için kullan.'),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _testingMic ? null : _testMic,
            icon: _testingMic
                ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.record_voice_over_outlined),
            label: Text(_testingMic ? 'Dinliyorum… bir şey söyle' : 'Mikrofonu dene'),
          ),
          const SizedBox(height: 12),
          const Text('Konuşma dili'),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'tr', label: Text('Türkçe')),
              ButtonSegment(value: 'en', label: Text('İngilizce')),
              ButtonSegment(value: '', label: Text('Otomatik')),
            ],
            selected: {st.speechLanguage},
            showSelectedIcon: false,
            onSelectionChanged: (sel) async {
              await st.setSpeechLanguage(sel.first);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 4),
          Text('İngilizce soruları sesle soracaksan "İngilizce" ya da "Otomatik" seç. Otomatikte dil her konuşmada '
              'yeniden sezilir; kısa cümlelerde yanılabilir.', style: Theme.of(context).textTheme.bodySmall),
          const _Sub('Ses ve okuma'),
          if (Platform.isAndroid) ...[
            DropdownButton<String?>(
              isExpanded: true,
              value: outKnown ? st.outputKey : null,
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Otomatik (kulaklık takılıysa oradan)'),
                ),
                for (final o in _outputs)
                  DropdownMenuItem<String?>(
                    value: o.key,
                    child: Text('${o.label} · ${o.kind.label}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (key) async {
                final opt = _outputs.where((o) => o.key == key).firstOrNull;
                await st.setOutput(key, opt?.label);
                if (mounted) setState(() {});
              },
            ),
            if (st.outputKey != null && !outKnown)
              Text('Seçili çıkış (${st.outputLabel}) şu an bağlı değil; otomatik seçim kullanılıyor.', style: error),
          ] else
            const Text('iPhone\'da kulaklık ve Bluetooth çıkışı Denetim Merkezi\'ndeki ses kartından seçilir; '
                'uygulama seçilen çıkışı kullanır.'),
          if (kSinav)
            _SwitchRow(
                kEgitim ? 'Sınavda ses yalnız kulaklıktan' : 'Ses yalnız kulaklıktan',
                'Telefonun hoparlörü kullanılmaz; ses yalnız kablolu, USB ya da Bluetooth kulaklıktan çıkar. '
                    'Kulaklık yoksa ya da koparsa program susar, okunacaklar atılır (eski Sesli Kontrol gibi).',
                st.examHeadphonesOnly,
                (v) async => st.setExamHeadphonesOnly(v),
                () => setState(() {})),
          if (kEgitim)
            _SwitchRow(
                kSinav ? 'Eğitimde ses yalnız kulaklıktan' : 'Ses yalnız kulaklıktan',
                'Açıkken Eğitim bölümü de telefonun hoparlörünü kullanmaz; kulaklık yoksa sesli okuma susar.',
                st.tutorHeadphonesOnly,
                (v) async => st.setTutorHeadphonesOnly(v),
                () => setState(() {})),
          const SizedBox(height: 8),
          Text('Okuma hızı: ${st.speechSpeed.toStringAsFixed(1)}×'),
          Slider(
            value: st.speechSpeed.clamp(0.7, 1.4).toDouble(),
            min: 0.7,
            max: 1.4,
            divisions: 7,
            label: '${st.speechSpeed.toStringAsFixed(1)}×',
            onChanged: (v) async {
              await st.setSpeechSpeed(v);
              if (mounted) setState(() {});
            },
          ),
          Text('Konuşma sesi: yüzde ${st.speechVolume}'),
          Slider(
            value: st.speechVolume.toDouble(),
            min: 20,
            max: 100,
            divisions: 8,
            label: 'yüzde ${st.speechVolume}',
            onChanged: (v) async {
              await st.setSpeechVolume(v.round());
              if (mounted) setState(() {});
            },
          ),
          const Text('Sesle de değişir: “sesi aç”, “sesi kıs”, “sesi yüzde elli yap”. Daha yüksek ses için telefonun ses tuşlarını kullanın.',
              style: TextStyle(fontSize: 12)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cevabı otomatik sesli oku'),
            value: st.autoSpeak,
            onChanged: (v) async {
              await st.setAutoSpeak(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Konuşurken sözümü kesebileyim'),
            subtitle: const Text('Sohbet modunda asistan konuşurken sen konuşmaya başlarsan susar ve seni dinler. '
                '"Kaldığın yerden devam et" dersen sürdürür; başka bir şey sorarsan yeni soruyu cevaplar. '
                'Hoparlörde de çalışır; kulaklıkla en iyi sonucu verir.'),
            value: st.bargeIn,
            onChanged: (v) async {
              await st.setBargeIn(v);
              if (mounted) setState(() {});
            },
          ),
          OutlinedButton.icon(
            onPressed: _testOutput,
            icon: const Icon(Icons.volume_up_outlined),
            label: const Text('Sesi dene'),
          ),

          // ------------------------------------------------ Model paketi
          const _Header('Model paketi', icon: Icons.inventory_2_outlined,
              subtitle: 'Telefona kurulu sesler ve yapay zeka modelleri'),
          if (s.models != null) ...[
            _info('Konuşma tanıma', 'Whisper ${s.models!.whisperSize} (Türkçe)'),
            _info('Seslendirme', 'Piper · ${s.models!.voiceName} · ${s.models!.voiceLicense}'),
            if (s.models!.hasEnglishVoice) _info('İngilizce ses', 'Piper · ${s.models!.englishVoiceName}'),
            _info('Dil modeli', s.models!.hasLlm ? s.models!.llmName : 'yok'),
            _info('Anlam araması', s.models!.hasEmbed ? s.models!.embedName : 'yok (yazım benzerliği kullanılır)'),
            _info('Disk kullanımı', 'yaklaşık ${s.models!.totalMb} MB'),
          ] else
            Text(s.modelProblem ?? 'Model paketi kurulu değil.'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.restart_alt),
            label: Text(s.models == null ? 'Model paketini kur' : 'Model paketini değiştir / yeniden kur'),
            onPressed: () async {
              await s.releaseModels();
              if (!context.mounted) return;
              await Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(builder: (_) => SetupScreen(services: s, forceReinstall: true)),
                (_) => false,
              );
            },
          ),

          // ------------------------------------------------ Koruma
          const _Header('Koruma', icon: Icons.shield_outlined,
              subtitle: 'Kapanma engeli, ekran kilidi'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kapanma engeli (yalnız “Programı kapat” ile kapanır)'),
            subtitle: const Text('Açıkken geri tuşu programdan çıkmaz; program yalnız “Programı kapat”taki yuvarlak düğmeye 3 saniye '
                'basılı tutulunca kapanır. Program başka bir yolla kapanırsa telefonun otomasyonu yeniden açar (kurulumu '
                'KURULUM.md\'de: iPhone\'da Kestirmeler, Samsung\'da Modlar ve Rutinler). Tam sürüm, Sınav Modülü ve Eğitim '
                'Modülü ayrı uygulamalardır: otomasyon her biri için ayrı kurulur. Program bir kestirme çalıştırmak ya da '
                'kopyalanan günlüğü yapıştırmak için ayrılınca yeniden açılmaz.'),
            value: st.closeGuard,
            onChanged: (v) async {
              await st.setCloseGuard(v);
              await st.setReopenAllowed(v, reason: 'Kapanma engeli kapalı');
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ekran kilitliyken ekranı karart'),
            subtitle: const Text('Ekran kilidi ana ekrandaki yuvarlak kilit düğmesiyle ve Sınav ekranının sağ üstündeki kilitle açılır; '
                'kilidi kaldırmak için kilit ekranındaki yuvarlak düğmeye 3 saniye basılı tutulur (halka dolar).'),
            value: st.dimOnLock,
            onChanged: (v) async {
              await st.setDimOnLock(v);
              if (mounted) setState(() {});
            },
          ),
          if (kSinav)
          SwitchListTile(
            key: const Key('examPreviewOff'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Canlı ön izlemeyi kapat (pil tasarrufu)'),
            subtitle: const Text('Açıkken Sınav ekranında kamera görüntüsü çizilmez; tarama, çekim ve cevaplama aynen çalışır. '
                'Pili çabuk biten telefonlarda (ör. iPhone 12 mini) pili korur. Kamerayı yerleştirirken kapatıp, yerleşince açmanız önerilir.'),
            value: st.examPreviewOff,
            onChanged: (v) async {
              await st.setExamPreviewOff(v);
              if (mounted) setState(() {});
            },
          ),

          // ------------------------------------------------ Eski kayıtları sil (Sınav kayıtları)
          if (kSinav) ...[
          const _Header('Eski kayıtları sil', icon: Icons.delete_sweep_outlined),
          const Text('Seçilen sürede oluşan sınav kayıtları silinir: cevaplar, taramalar, sesle okunan sorular. Test sürerken silinmez; '
              'ayarlar, yüklediğin soru setleri ve kitaplık silinmez.'),
          Wrap(
            spacing: 8,
            children: [
              for (final w in cleanupWindows)
                OutlinedButton(
                  key: Key('cleanup_${w.$1}'),
                  onPressed: () => _cleanup(w.$1, w.$2),
                  child: Text(w.$2),
                ),
            ],
          ),
          ],

          // ------------------------------------------------ Kapanma kayıtları ve günlük
          const _Header('Kapanma kayıtları ve günlük', icon: Icons.bug_report_outlined,
              subtitle: 'Program kendiliğinden kapanırsa nedenini görmek ve göndermek için'),
          const Text('Android programı neden kapattığını kaydeder (bellek yetmedi, çöktü, kullanıcı kapattı…); program da ne '
              'yaptığını günlüğe yazar. "Kopyala"ya bas, sonra mesaja yapıştırıp gönder. API anahtarların günlüğe yazılmaz.'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(
              key: const Key('logCopy'),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Kopyala'),
              onPressed: () async {
                final text = await AppLog.report(device: s.profile.summary);
                await Clipboard.setData(ClipboardData(text: text));
                // günlüğü yapıştırmak için programdan çıkılacak: "kapanınca yeniden aç" otomasyonu programı hemen geri açmasın
                // (eski Sesli Kontrol: GÜNLÜK-YAPIŞTIRMA); program öne gelince bayrak kalkar
                await AppGuard.leaving('günlük yapıştırmak için kopyalandı');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Kapanma kayıtları ve günlük kopyalandı; mesaja yapıştırabilirsin.')));
                }
              },
            ),
            OutlinedButton.icon(
              key: const Key('logShow'),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Göster'),
              onPressed: () async {
                final text = await AppLog.report(device: s.profile.summary, lines: 60);
                if (!mounted) return;
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Kapanma kayıtları ve günlük'),
                    content: SingleChildScrollView(child: SelectableText(text, style: const TextStyle(fontSize: 12))),
                    actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat'))],
                  ),
                );
              },
            ),
          ]),

          // ------------------------------------------------ Hakkında
          const _Header('Hakkında', icon: Icons.info_outline,
              subtitle: '$kAppName 2.1 · telefon bilgisi ve gizlilik'),
          Text(s.profile.summary),
          const SizedBox(height: 4),
          Text(st.cloudEnabled
              ? 'İnternet modu açık: sorular (ve kameradan okuttuğun sayfanın fotoğrafı) cevaplanmak üzere '
                  'işaretlediğin yapay zeka firmalarına ya da Modal sunucuna gönderilir. API anahtarların yalnız '
                  'bu telefonda saklanır. Kapatırsan her şey telefonda, internetsiz çalışır.'
              : 'Tüm işlemler telefonda yapılır. Doküman, ses ve görüntü internete gönderilmez.'),
          const SizedBox(height: 32),
        ]),
      ),
    );
  }

  /// Başlıklardan (_Header) bölünen ayarları, dokununca açılan ayrı kartlara yerleştirir.
  /// Aynı anda yalnız bir başlık açıktır (ekran uzamasın).
  List<Widget> _grouped(List<Widget> items) {
    final out = <Widget>[];
    _Header? head;
    var group = <Widget>[];
    void flush() {
      final h = head;
      if (h != null) {
        final open = _open == h.title;
        out
          ..add(_FoldCard(
            header: h,
            open: open,
            onToggle: () => setState(() => _open = open ? null : h.title),
            children: group,
          ))
          ..add(const SizedBox(height: 10));
      } else {
        out.addAll(group);
      }
      group = <Widget>[];
    }

    for (final w in items) {
      if (w is _Header) {
        flush();
        head = w;
      } else {
        group.add(w);
      }
    }
    flush();
    return out;
  }

  /// Sayı seçtiren satır (seçenekler arasında yoksa geçerli değer de listeye eklenir).
  /// Açma/kapama + saat seçimi (gün içi dakika).
  Widget _timeSwitch(String title, bool on, int minutes, Future<void> Function(bool) setOn, Future<void> Function(int) setMinutes) {
    return Row(
      children: [
        Expanded(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title),
            value: on,
            onChanged: (v) async {
              await setOn(v);
              if (mounted) setState(() {});
            },
          ),
        ),
        if (on)
          TextButton(
            onPressed: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
              );
              if (picked == null) return;
              await setMinutes(picked.hour * 60 + picked.minute);
              if (mounted) setState(() {});
            },
            child: Text(ExamTimer.label(minutes)),
          ),
      ],
    );
  }

  bool _kindAvailable(CameraKind k) {
    if (k == CameraKind.usb) return Platform.isAndroid && UvcCameraSource.supported;
    return true;
  }

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 130, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(child: Text(value)),
          ],
        ),
      );
}

/// Ayar bölümü başlığı (kartlara bölmek için işaret olarak da kullanılır).
/// "Sınav: 2 model · Eğitim: 1 model" özeti.
String _enginesSummary(SettingsStore st) {
  final e = st.engines;
  final sinav = e.active(AiScope.sinav).length;
  final egitim = e.active(AiScope.egitim).length;
  final local = 'Yerel model: ${(localModeLabels[st.localMode] ?? '').split(' (').first.toLowerCase()}';
  if (sinav == 0 && egitim == 0) {
    return 'Gemini, Claude, ChatGPT, Modal: anahtarını gir, modelleri Sınav ve Eğitim için işaretle · $local';
  }
  return 'Sınav: $sinav model · Eğitim: $egitim model işaretli · $local';
}

class _Header extends StatelessWidget {
  const _Header(this.title, {required this.icon, this.subtitle});
  final String title;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 8),
        child: Row(children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
        ]),
      );
}

/// Bir ayar başlığının içindeki alt başlık.
class _Sub extends StatelessWidget {
  const _Sub(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// Dokununca açılıp kapanan ayar bölümü (eski iPhone Sesli Kontrol'ün Ayarlar'ı gibi): beyaz yuvarlak köşeli kutu, kalın başlık,
/// sağda ok; biri açılınca öteki kapanır, açılışta hepsi kapalıdır.
class _FoldCard extends StatelessWidget {
  const _FoldCard({required this.header, required this.open, required this.onToggle, required this.children});
  final _Header header;
  final bool open;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sub = header.subtitle;
    return Card(
      key: ValueKey('foldcard-${header.title}'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              key: ValueKey('fold-${header.title}'),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(header.title, style: theme.textTheme.titleMedium),
                        if (sub != null) Text(sub, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ]),
              ),
            ),
          ),
          if (open) ...[
            const Divider(height: 0.5),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ],
        ],
      ),
    );
  }
}

/// Sayı seçimi (açılır liste): ayar adı solda, değer sağda.
class _IntChoice extends StatelessWidget {
  const _IntChoice({required this.label, required this.value, required this.values, required this.onChanged});
  final String label;
  final int value;
  final List<int> values;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = {...values, value}.toList()..sort();
    return Row(
      children: [
        Expanded(child: Text(label)),
        DropdownButton<int>(
          value: value,
          items: [for (final v in items) DropdownMenuItem<int>(value: v, child: Text('$v'))],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}


/// Açıklamalı anahtar satırı.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow(this.title, this.subtitle, this.value, this.save, this.refresh);
  final String title;
  final String? subtitle;
  final bool value;
  final Future<void> Function(bool v) save;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: value,
        onChanged: (v) async {
          await save(v);
          refresh();
        },
      );
}

/// Adlı seçenekler arasından seçim.
class _LabeledChoice<T> extends StatelessWidget {
  const _LabeledChoice(this.label, this.value, this.options, this.onChanged);
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = {...options};
    if (!items.containsKey(value)) items[value] = '$value';
    // Seçenek adı uzunsa (dar telefonda ayar adı tek sözcüklük sütuna sıkışmasın) ad üstte, liste altta tam genişlikte
    final long = items.values.any((v) => v.length > 16);
    final dropdown = DropdownButton<T>(
      isExpanded: long,
      value: value,
      items: [
        for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
    if (long) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(label), dropdown]),
      );
    }
    return Row(
      children: [
        Expanded(child: Text(label)),
        dropdown,
      ],
    );
  }
}
