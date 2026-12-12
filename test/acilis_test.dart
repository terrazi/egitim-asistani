import 'package:egitim_asistani/core/app_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String d(String r, {bool history = false}) =>
      AppLog.describeLaunch(referrer: r, fromHistory: history, own: AppLog.kPackageHint);

  test('Günlükte programı kimin açtığı ayırt edilir (elle mi, Samsung rutini mi)', () {
    expect(d('com.sec.android.app.launcher'), 'ana ekrandan, elle (com.sec.android.app.launcher)');
    expect(d('com.samsung.android.app.routines'), 'Samsung Modlar ve Rutinler, otomatik (com.samsung.android.app.routines)');
    expect(d('com.sec.android.app.launcher', history: true), startsWith('son uygulamalardan, elle'));
    expect(d('com.android.systemui'), startsWith('bildirimden'));
    expect(d(''), 'açan bilinmiyor (sistem)');
    expect(d('com.ornek.egitim_asistani.sinav'), startsWith('programın kendisi'));
    expect(d('com.whatsapp'), 'başka bir uygulama (com.whatsapp)');
  });
}
