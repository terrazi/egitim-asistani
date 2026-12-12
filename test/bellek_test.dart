import 'package:egitim_asistani/ai/llama_engines.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ({int context, bool small})? android(int free, {int model = 2463, int ctx = 4096, bool cautious = false}) =>
      LlamaLlmEngine.fitFor(freeMb: free, modelMb: model, contextSize: ctx, android: true, cautious: cautious);
  ({int context, bool small})? iphone(int free, {int model = 1300, int ctx = 4096}) =>
      LlamaLlmEngine.fitFor(freeMb: free, modelMb: model, contextSize: ctx, android: false);

  test('Samsung günlüğü (12.12.2026): 2292 MB boşken 4B açılmaz; 2622 MB boşken küçük partiyle açılır', () {
    expect(android(2292), isNull); // açılınca "BELLEK YETMEDİ" ile kapanmıştı
    expect(android(2622), (context: 2048, small: true)); // çalışmıştı; şimdi hesaplama arabelleği de küçük
    expect(android(2863), (context: 2048, small: false)); // model + 400 MB
    expect(android(3963), (context: 4096, small: false)); // model + 1500 MB
  });

  test('Önceki açılışta kapandıysa dar bellekte açılmaz (temkinli)', () {
    expect(android(2622, cautious: true), isNull);
    expect(android(2863, cautious: true), (context: 2048, small: false));
    expect(LlamaLlmEngine.neededMb(modelMb: 2463, android: true), 2463);
    expect(LlamaLlmEngine.neededMb(modelMb: 2463, android: true, cautious: true), 2863);
  });

  test('Bağlam zaten 2048 ise küçültülmez; model boyutu bilinmiyorsa dokunulmaz', () {
    expect(android(2900, ctx: 2048), (context: 2048, small: false));
    expect(android(500, model: 0), (context: 4096, small: false));
  });

  test('iPhone: eski kural (modelin yarısından az boş bellekte açılmaz)', () {
    expect(iphone(600), isNull);
    expect(iphone(700), (context: 2048, small: false));
    expect(iphone(2800), (context: 4096, small: false));
  });

  test('2048 bağlamda uzun istem cevaba yer bırakmıyorsa kısaltılır', () {
    final long = [ChatTurn(TurnRole.system, 'k' * 1500), ChatTurn(TurnRole.user, 'ş' * 3600)];
    expect(QuestionSolver.estimateTokens(long) + QuestionSolver.answerRoom > 2048, isTrue);
    expect(QuestionSolver.estimateTokens(long) + QuestionSolver.answerRoom > 4096, isFalse);
  });
}
