import 'package:egitim_asistani/core/exam_timer.dart';
import 'package:egitim_asistani/settings/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Sınav zamanlayıcısı', () {
    test('sonraki tetikleme: saat geçmediyse bugün, geçtiyse yarın', () {
      expect(ExamTimer.nextFire(DateTime(2026, 12, 9, 8, 0), 9 * 60), DateTime(2026, 12, 9, 9, 0));
      expect(ExamTimer.nextFire(DateTime(2026, 12, 9, 9, 0), 9 * 60), DateTime(2026, 12, 10, 9, 0));
      expect(ExamTimer.nextFire(DateTime(2026, 12, 31, 23, 30), 10), DateTime(2027, 1, 1, 0, 10));
    });

    test('saat gelince ve on dakika içinde tetiklenir; öncesinde ve sonrasında tetiklenmez', () {
      bool due(DateTime now, {String? last, bool enabled = true}) =>
          ExamTimer.due(now, enabled: enabled, minutes: 9 * 60, lastFiredDay: last);
      expect(due(DateTime(2026, 12, 9, 8, 59, 59)), isFalse);
      expect(due(DateTime(2026, 12, 9, 9, 0)), isTrue);
      expect(due(DateTime(2026, 12, 9, 9, 10)), isTrue);
      expect(due(DateTime(2026, 12, 9, 9, 10, 1)), isFalse);
      expect(due(DateTime(2026, 12, 9, 9, 3), enabled: false), isFalse);
    });

    test('aynı gün ikinci kez tetiklenmez, ertesi gün yeniden tetiklenir', () {
      final now = DateTime(2026, 12, 9, 9, 2);
      expect(ExamTimer.due(now, enabled: true, minutes: 540, lastFiredDay: ExamTimer.dayKey(now)), isFalse);
      expect(ExamTimer.due(DateTime(2026, 12, 10, 9, 2), enabled: true, minutes: 540, lastFiredDay: ExamTimer.dayKey(now)), isTrue);
    });

    test('geçmiş bir saat seçilince hemen açılmaz (ilk açılış yarın); ileri saat bugün açılır', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final st = await SettingsStore.load();
      final now = DateTime.now();
      final nowMin = now.hour * 60 + now.minute;
      // Şimdiki dakika (az önce geçti): zamanlayıcı açılır açılmaz tetiklenmemeli.
      await st.setExamTimerMinutes(nowMin);
      await st.setExamTimerEnabled(true);
      expect(
        ExamTimer.due(DateTime.now(), enabled: st.examTimerEnabled, minutes: st.examTimerMinutes, lastFiredDay: st.examTimerFired),
        isFalse,
      );
      expect(st.examTimerFired, ExamTimer.dayKey(now));
      // İleri bir saat (gün bitmiyorsa): bugün tetiklenebilir durumda kalır.
      if (nowMin < 1438) {
        await st.setExamTimerMinutes(nowMin + 2);
        expect(st.examTimerFired, isNull);
      }
      // Kapatıp açınca da aynı kural.
      await st.setExamTimerMinutes(nowMin);
      await st.setExamTimerEnabled(false);
      await st.setExamTimerEnabled(true);
      expect(st.examTimerFired, ExamTimer.dayKey(now));
    });

    test('saat yazımı ve sınırlar', () {
      expect(ExamTimer.label(7 * 60 + 5), '07:05');
      expect(ExamTimer.label(-3), '00:00');
      expect(ExamTimer.label(5000), '23:59');
      expect(ExamTimer.dayKey(DateTime(2026, 3, 4)), '2026-03-04');
    });
  });
}
