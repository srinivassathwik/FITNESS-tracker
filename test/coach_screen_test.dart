import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/coach.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/main.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The answer must be on screen right after asking, with no scrolling by the user.
void main() {
  sqfliteFfiInit();

  Future<void> open(WidgetTester t, {Size size = const Size(390, 844), double text = 1}) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearTextScaleFactorTestValue();
    });
    late AppDb db;
    late AppController c;
    await t.runAsync(() async {
      db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
      c = AppController(db, FakeTracker(), clock: () => DateTime(2026, 12, 21, 12));
      await c.init();
      await c.completeOnboarding(
          UserProfile(
              name: 'S', sex: Sex.male, birthDate: DateTime(1996, 6, 15), heightCm: 170, weightKg: 70,
              goal: Goal.maintain, dietPref: DietPref.veg),
          8000);
    });
    addTearDown(() => db.close());
    await t.pumpWidget(buildAppForTest(c));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('Coach').first);
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String q) async {
    await t.enterText(find.byType(TextField), q);
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
  }

  /// The first line of the answer lies between the tab bar and the question box.
  void expectVisible(WidgetTester t, Finder answer) {
    expect(answer, findsOneWidget);
    final top = t.getTopLeft(answer).dy;
    expect(top, greaterThanOrEqualTo(t.getBottomLeft(find.byType(TabBar)).dy));
    expect(top + 20, lessThan(t.getTopLeft(find.byType(TextField)).dy));
  }

  for (final (name, size, text) in [
    ('normal phone', const Size(390, 844), 1.0),
    ('small phone', const Size(320, 640), 1.0),
    ('small phone, large text', const Size(320, 640), 1.6),
  ]) {
    testWidgets('every answer is visible straight away: $name', (t) async {
      await open(t, size: size, text: text);
      for (final q in suggestedQuestions) {
        await type(t, q);
        expect(t.takeException(), isNull, reason: q);
        final c = t.widgetList<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true && w.key is GlobalKey));
        expect(c.length, 1, reason: q);
        final latest = find.byWidget(c.first);
        final texts = find.descendant(of: latest, matching: find.byType(Text));
        expectVisible(t, find.byWidget(t.widget(texts.at(1)))); // 0 = question, 1 = answer
      }
    });
  }

  testWidgets('tapping a suggestion shows the answer', (t) async {
    await open(t);
    await t.tap(find.text('How much protein do I need?'));
    await t.pumpAndSettle();
    expectVisible(t, find.textContaining('58-70 g of protein'));
  });

  testWidgets('the question box is on screen before and after asking', (t) async {
    await open(t);
    expect(t.getBottomLeft(find.byType(TextField)).dy, lessThan(844));
    await type(t, 'How much sleep do I need?');
    expect(t.getBottomLeft(find.byType(TextField)).dy, lessThan(844));
  });

  testWidgets('an asked suggestion is not offered again; the rest stay one tap away', (t) async {
    await open(t);
    await type(t, suggestedQuestions.first);
    expect(find.widgetWithText(ActionChip, suggestedQuestions.first), findsNothing);
    expect(find.widgetWithText(ActionChip, suggestedQuestions[1]), findsOneWidget);
  });

  testWidgets('an unknown question also gets a visible reply; empty does nothing', (t) async {
    await open(t);
    await type(t, '   ');
    expect(find.text('Ask a question'), findsOneWidget);
    await type(t, 'which stock should I buy');
    expectVisible(t, find.textContaining('I will not guess'));
  });

  testWidgets('works with the keyboard open and animations off', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(t, size: const Size(320, 640));
    t.view.viewInsets = const FakeViewPadding(bottom: 600); // 300 logical px keyboard
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await type(t, 'How much water should I drink?');
    expect(t.takeException(), isNull);
  });
}
