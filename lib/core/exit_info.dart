/// Android'in bildirdiği son kapanma nedenini (ApplicationExitInfo) Türkçe özetler.
library;

String? describeExit(Map<String, Object?>? m) {
  if (m == null) return null;
  final reason = (m['reason'] as num?)?.toInt() ?? 0;
  final pssMb = ((m['pssKb'] as num?)?.toInt() ?? 0) ~/ 1024;
  final time = DateTime.fromMillisecondsSinceEpoch((m['time'] as num?)?.toInt() ?? 0);
  String two(int v) => v.toString().padLeft(2, '0');
  final when = '${two(time.day)}.${two(time.month)} ${two(time.hour)}:${two(time.minute)}';
  final why = switch (reason) {
    1 => 'uygulama kendini kapattı',
    2 => 'sistem durdurdu (çoğunlukla bellek yetersizliği)',
    3 => 'bellek yetersizliği',
    4 => 'uygulama hatası',
    5 => 'yerel kod hatası (dil modeli ya da ses motoru)',
    6 => 'uygulama yanıt vermedi',
    9 => 'aşırı kaynak kullanımı',
    10 || 11 => 'kullanıcı kapattı',
    16 => 'uygulama güncellendi',
    _ => 'diğer (kod $reason)',
  };
  return '$why · $when${pssMb > 0 ? ' · bellek $pssMb MB' : ''}';
}
