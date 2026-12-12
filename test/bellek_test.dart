import 'package:egitim_asistani/ai/llama_engines.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int? android(int free, {int model = 2463, int ctx = 4096}) =>
      LlamaLlmEngine.contextFor(freeMb: free, modelMb: model, contextSize: ctx, android: true);
  int? iphone(int free, {int model = 1300, int ctx = 4096}) =>
      LlamaLlmEngine.contextFor(freeMb: free, modelMb: model, contextSize: ctx, android: false);

  test('Samsung günlüğü (12.12.2026): 2292 MB boşken 4B açılmaz (açılınca "BELLEK YETMEDİ" ile kapanmıştı)', () {
    expect(android(2292), isNull);
    expect(android(2622), isNull); // 161 MB pay: kapanma sınırında
    expect(android(2863), 2048); // model + 400 MB: kısa bağlamla açılır
    expect(android(3963), 4096); // model + 1500 MB: tam bağlam
  });

  test('Bağlam zaten 2048 ise küçültülmez; model boyutu bilinmiyorsa dokunulmaz', () {
    expect(android(2900, ctx: 2048), 2048);
    expect(android(500, model: 0), 4096);
  });

  test('iPhone: eski kural (modelin yarısından az boş bellekte açılmaz)', () {
    expect(iphone(600), isNull);
    expect(iphone(700), 2048);
    expect(iphone(2800), 4096);
  });
}
