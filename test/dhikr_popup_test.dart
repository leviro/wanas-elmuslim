import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/dhikr_popup.dart';
import 'package:wanasmuslim/features/popup/popup_settings_screen.dart';

import 'support.dart';

void main() {
  test('an addition is at most a hundred letters', () {
    expect(phraseProblem('   '), isNotNull);
    expect(phraseProblem('س' * 100), isNull);
    expect(phraseProblem('س' * 101), isNotNull);
    // A letter with its harakat is one letter.
    expect(phraseProblem('لِّ' * 100), isNull);
  });

  test('settings survive storage, and damaged ones are off', () {
    const popup = DhikrPopup(
      on: true,
      every: 5,
      seconds: 10,
      left: true,
      own: ['ذكري'],
    );
    expect(DhikrPopup.decode(popup.encode()).encode(), popup.encode());
    expect(popup.encodeForAndroid(), contains('سبحان الله'));
    expect(popup.encodeForAndroid(), contains('ذكري'));
    for (final raw in [null, 'x', '{"own": 3}', '{"every": 7}']) {
      final back = DhikrPopup.decode(raw);
      expect((back.on, back.every), (false, 0), reason: raw);
    }
    expect(DhikrPopup.decode('{"seconds": 1}').seconds, kMinPopupSeconds);
    expect(DhikrPopup.decode('{"seconds": 99}').seconds, kMaxPopupSeconds);
  });

  test('a sound is kept per phrase and sent only while the voice is on', () {
    const popup = DhikrPopup(
      own: ['ذكري'],
      sounds: {'سبحان الله': '/a.ogg', 'ذكري': '/b.ogg'},
    );
    expect(popup.voice, isFalse);
    expect(popup.encodeForAndroid(), isNot(contains('/a.ogg')));
    final voiced = popup.copyWith(voice: true);
    expect(voiced.encodeForAndroid(), contains('/a.ogg'));
    expect(voiced.encodeForAndroid(), contains('"voice":true'));
    expect(DhikrPopup.decode(voiced.encode()).sounds, popup.sounds);
    // A sound of a phrase that is gone goes with it.
    final gone = DhikrPopup.decode('{"sounds": {"ليس هنا": "/c.ogg"}}');
    expect(gone.sounds, isEmpty);
  });

  testWidgets('it is off until turned on, and takes an addition', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const PopupSettingsScreen());
    expect(services.user.dhikrPopup.on, isFalse);

    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('تشغيل التذكير'));
    await settle();
    expect(services.user.dhikrPopup.on, isTrue);

    await tester.scrollUntilVisible(find.text('أضف ذكرًا'), 200);
    await tester.ensureVisible(find.text('أضف ذكرًا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أضف ذكرًا'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.tap(find.text('إضافة'));
    await settle();
    expect(services.user.dhikrPopup.own, ['أستغفر الله']);
    await tester.pumpWidget(const SizedBox());
  });
}
