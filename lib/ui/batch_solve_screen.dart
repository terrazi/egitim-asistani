import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';
import '../audio/stt_service.dart';
import '../core/system_channel.dart';
import '../core/user_data.dart';
import '../core/voice_commands.dart';
import '../online/assist.dart';
import '../online/online_helper.dart';
import '../rag/question_parser.dart';
import 'widgets.dart';

class _Item {
  _Item(this.text) : parsed = parseQuestion(text);
  final String text;
  final ParsedQuestion parsed;
  String? letter;
  String summary = '';
  String reason = '';
  String? note;
  bool done = false;
  bool running = false;
}

/// Toplu taramada toplanan soruları sırayla çözer; her cevabı sesli söyler.
/// Telefon ısınınca ya da pil azalınca mola verir; bitince bildirim gösterir.
/// Aralarda sesli komut dinler: "dur", "devam et", "tekrar söyle", "neden",
/// "sonraki soru", "12. soruya dön".
class BatchSolveScreen extends StatefulWidget {
  const BatchSolveScreen({super.key, required this.services, required this.questions});
  final AppServices services;
  final List<String> questions;

  @override
  State<BatchSolveScreen> createState() => _BatchSolveScreenState();
}

class _BatchSolveScreenState extends State<BatchSolveScreen> {
  AppServices get s => widget.services;
  late final List<_Item> _items = [for (final q in widget.questions) _Item(q)];
  int _index = 0;
  bool _paused = false;
  bool _stopped = false;
  bool _voice = true;
  String _status = '';
  final _started = DateTime.now();

  @override
  void initState() {
    super.initState();
    unawaited(SystemChannel.keepScreenOn(true));
    unawaited(SystemChannel.requestNotifications());
    unawaited(_run());
  }

  @override
  void dispose() {
    _stopped = true;
    s.solver.cancel();
    unawaited(s.stopSpeaking());
    unawaited(SystemChannel.keepScreenOn(false));
    super.dispose();
  }

  Future<void> _say(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await s.tts?.speak(text);
    } catch (_) {}
  }

  /// Telefon ısındıysa ya da pil azaldıysa bekler.
  Future<void> _guard() async {
    for (var tries = 0; tries < 20 && !_stopped; tries++) {
      final heat = await SystemChannel.thermalLoad().catchError((Object _) => -1.0);
      final bat = await SystemChannel.batteryInfo();
      final hot = heat >= 0.85;
      final low = bat != null && !bat.charging && bat.level <= 15;
      if (!hot && !low) {
        if (_status.isNotEmpty && mounted) setState(() => _status = '');
        return;
      }
      final msg = hot ? 'Telefon ısındı; bir dakika mola veriyorum.' : 'Pil azaldı (%${bat!.level}). Şarja takarsan devam ederim.';
      if (mounted) setState(() => _status = msg);
      if (tries == 0) await _say(msg);
      await Future<void>.delayed(const Duration(seconds: 60));
    }
  }

  Future<void> _run() async {
    final model = s.settings.onlineMode == 'kapali' ? null : onlineModelFrom(s.settings);
    final online = model != null && await hasInternet();
    await _say('${_items.length} soru var, çözmeye başlıyorum.');
    while (_index < _items.length && !_stopped) {
      if (_paused) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        continue;
      }
      await _guard();
      if (_stopped) break;
      final it = _items[_index];
      if (!it.done) {
        setState(() => it.running = true);
        await _solve(it, online ? model : null);
        if (!mounted || _stopped) break;
        setState(() => it.running = false);
        if (!it.done) continue; // duraklatıldı: devam edilince aynı soru yeniden çözülür
        final n = questionLabel(it, _index);
        await _say('$n: ${it.summary}${it.note != null ? '. ${it.note}' : ''}');
      }
      if (_voice && !_stopped) await _listenCommand();
      if (!_paused) _index++;
    }
    if (!mounted || _stopped) return;
    final key = [for (var i = 0; i < _items.length; i++) '${i + 1}-${_items[i].letter ?? '?'}'].join(' ');
    final mins = DateTime.now().difference(_started).inMinutes;
    await _say('Bitti. ${_items.length} soru çözüldü.');
    await SystemChannel.notify('Toplu çözüm bitti', '${_items.length} soru, $mins dakika. Cevaplar: $key');
  }

  static String questionLabel(_Item it, int i) {
    final m = RegExp(r'^\s*(\d{1,3})\s*[.)]').firstMatch(it.text);
    return m != null ? '${m.group(1)}. soru' : '${i + 1}. soru';
  }

  Future<void> _solve(_Item it, OnlineModel? model) async {
    try {
      final a = await s.solver.solve(it.parsed, useAi: s.settings.aiAnswers, deepThinking: s.settings.deepThinking);
      if (_paused || _stopped) return; // yarıda kesildi
      final sol = a.solution;
      it.letter = sol?.answer;
      it.summary = sol?.summary ?? (a.note ?? 'Çözülemedi');
      it.reason = sol?.explanation ?? '';
      final uncertain = a.lowConfidence || sol?.answer == null;
      if (model != null && (s.settings.onlineMode == 'her_soru' || uncertain) && it.parsed.options.isNotEmpty) {
        try {
          final v = await examSecondOpinion(model, it.parsed);
          if (v != null) {
            if (v.letter == it.letter) {
              s.userData.addLearned(question: it.text, answer: v.letter, reason: v.reason, source: 'cevrimici');
            } else {
              it.note = '${v.label} ${v.letter} diyor${it.letter != null ? '; telefondaki model ${it.letter} demişti' : ''}';
              it.letter = v.letter;
              it.summary = 'Cevap: ${v.letter}) ${it.parsed.option(v.letter)?.text ?? ''}';
              it.reason = v.reason;
            }
          }
        } catch (_) {}
      } else if (uncertain && it.letter != null) {
        it.note = 'Bu cevaptan emin değilim';
      }
      it.done = true;
      s.scan.markAnswered(it.text, it.summary);
      s.userData.addHistory(HistoryEntry(
          time: DateTime.now(), question: it.text, answer: it.summary, letter: it.letter, source: 'toplu tarama'));
    } catch (e) {
      if (_paused || _stopped) return;
      it.summary = 'Çözülemedi: ${friendlyError(e)}';
      it.done = true;
    }
  }

  /// Cevaptan sonra kısa süre sesli komut bekler.
  Future<void> _listenCommand() async {
    final stt = s.stt;
    if (stt == null) return;
    try {
      final mic = await s.resolveMic();
      final r = await stt.listenOnce(device: mic?.device);
      if (r.outcome != SttOutcome.text || !mounted) return;
      final f = r.text;
      final jump = RegExp(r'(\d{1,3})\s*\.?\s*soru').firstMatch(f);
      if (jump != null) {
        final n = int.parse(jump.group(1)!);
        final i = _items.indexWhere((x) => questionLabel(x, 0).startsWith('$n.'));
        if (i >= 0) {
          setState(() => _index = i - 1); // döngü bir artıracak
          if (_items[i].done) await _say('$n. soru: ${_items[i].summary}');
          return;
        }
      }
      final cmd = parseCommand(f);
      switch (cmd?.action) {
        case CommandAction.stop:
          setState(() => _paused = true);
          await _say('Durdum. Devam etmek için "devam et" de ya da düğmeye bas.');
          await _waitResumeByVoice();
        case CommandAction.repeat:
          final it = _items[_index];
          await _say('${questionLabel(it, _index)}: ${it.summary}');
        case CommandAction.why:
          final it = _items[_index];
          await _say(it.reason.isEmpty ? 'Gerekçe yazılmadı.' : it.reason);
        case CommandAction.finishScan || CommandAction.goBack:
          break;
        default:
          break;
      }
    } catch (_) {}
  }

  Future<void> _waitResumeByVoice() async {
    final stt = s.stt;
    while (_paused && !_stopped && stt != null && mounted) {
      final mic = await s.resolveMic();
      final r = await stt.listenOnce(device: mic?.device);
      if (r.outcome == SttOutcome.text && parseCommand(r.text)?.action == CommandAction.resume) {
        setState(() => _paused = false);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = _items.where((i) => i.done).length;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stopped = true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Toplu çözüm · $done/${_items.length}'),
          actions: [
            IconButton(
              tooltip: _voice ? 'Sesli komutları kapat' : 'Sesli komutları aç',
              icon: Icon(_voice ? Icons.mic : Icons.mic_off),
              onPressed: () => setState(() => _voice = !_voice),
            ),
          ],
        ),
        body: Column(children: [
          LinearProgressIndicator(value: _items.isEmpty ? 0 : done / _items.length),
          if (_status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Icon(Icons.thermostat, color: theme.colorScheme.error),
                const SizedBox(width: 8),
                Expanded(child: Text(_status)),
              ]),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final it = _items[i];
                return Card(
                  child: ListTile(
                    leading: it.running
                        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
                        : CircleAvatar(child: Text(it.letter ?? (it.done ? '?' : '${i + 1}'))),
                    title: Text(it.parsed.stem.isEmpty ? it.text : it.parsed.stem, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(it.done ? '${it.summary}${it.note != null ? '\n${it.note}' : ''}' : 'Bekliyor'),
                    isThreeLine: it.note != null,
                    onTap: it.done ? () => _say('${questionLabel(it, i)}: ${it.summary}. ${it.reason}') : null,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _stopped || done == _items.length
                        ? null
                        : () {
                            setState(() => _paused = !_paused);
                            if (_paused) {
                              s.solver.cancel();
                              unawaited(s.stopSpeaking());
                            }
                          },
                    icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                    label: Text(_paused ? 'Devam' : 'Duraklat'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    label: const Text('Kapat'),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
