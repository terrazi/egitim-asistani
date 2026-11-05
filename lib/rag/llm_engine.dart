/// Cihaz içi dil modeli soyutlaması. Uygulamadaki gerçek motor
/// `lib/ai/llama_engines.dart` içindeki [LlamaLlmEngine]'dir (llama.cpp).
library;

enum TurnRole { system, user, assistant }

class ChatTurn {
  const ChatTurn(this.role, this.text);
  final TurnRole role;
  final String text;
}

abstract class LlmEngine {
  String get name;

  /// Modeli belleğe yükler (ilk soruyu hızlandırmak için önceden çağrılır).
  Future<void> warmUp();

  /// Sohbet geçmişine göre cevabı parça parça (token) üretir.
  ///
  /// [thinkBudget] > 0 ise model cevaptan önce en fazla bu kadar token
  /// "düşünür" (derin düşünme; daha doğru ama daha yavaş). Düşünme metni
  /// cevaba karışmaz, [onThinking] ile ayrıca bildirilir. Model düşünmeyi
  /// desteklemiyorsa normal üretime dönülür.
  ///
  /// [grammar] (GBNF) verilirse çıktı bu biçime zorlanır (ör. soru çözücüde
  /// her satır "A) seçenek: DOĞRU - gerekçe"). Desteklenmezse yok sayılır.
  Stream<String> chat(
    List<ChatTurn> turns, {
    int maxTokens = 256,
    double temperature = 0.3,
    int thinkBudget = 0,
    void Function(String thought)? onThinking,
    String? grammar,
  });

  /// Süren üretimi durdurur.
  void cancel();

  /// Belleği boşalt (uygulama arka plana geçince / boşta kalınca).
  Future<void> release();
}
