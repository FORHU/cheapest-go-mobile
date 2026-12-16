import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/shared/brand/ago_logo_motion.dart';

/// The splash logo's contract, which is about *when* it leaves rather than how it looks.
///
/// The gate hands the screen over the moment this says it is finished, so leaving early
/// strands a half-drawn mark and never leaving strands the app on the splash. Both have
/// happened on a handset; neither is visible in a screenshot.
void main() {
  Widget host({required bool ready, VoidCallback? onDone, bool calm = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: calm),
        child: MaterialApp(
          home: Scaffold(body: AgoLogoMotion(ready: ready, onDone: onDone)),
        ),
      );

  /// The whole mark's opacity, which is what the exit fades.
  double fade(WidgetTester tester) => tester
      .widgetList<Opacity>(find.byType(Opacity))
      .first
      .opacity;

  testWidgets('holds while the app is still loading', (tester) async {
    var done = false;
    await tester.pumpWidget(host(ready: false, onDone: () => done = true));

    // Well past the intro and the hold.
    await tester.pump(const Duration(milliseconds: 2000));
    expect(done, isFalse, reason: 'nothing is ready, so there is nothing to hand over to');
    expect(fade(tester), 1.0, reason: 'it should not be fading out');

    // The shimmer repeats forever; stop it so the test can end.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('does not cut the intro short when the app is ready immediately', (tester) async {
    var done = false;
    await tester.pumpWidget(host(ready: true, onDone: () => done = true));

    await tester.pump(const Duration(milliseconds: 900));
    expect(done, isFalse, reason: 'still assembling');

    // Intro 1320ms + 250ms hold + 900ms exit.
    await tester.pump(const Duration(milliseconds: 500)); // 1400: intro done, holding
    expect(done, isFalse, reason: 'the hold has not elapsed');

    await tester.pump(const Duration(milliseconds: 200)); // 1600: settled, exit starts
    await tester.pump(const Duration(milliseconds: 900)); // exit runs out
    await tester.pump(const Duration(milliseconds: 50));
    expect(done, isTrue, reason: 'assembled, held, and flown away');
  });

  testWidgets('leaves once the app becomes ready mid-hold', (tester) async {
    var done = false;
    await tester.pumpWidget(host(ready: false, onDone: () => done = true));
    await tester.pump(const Duration(milliseconds: 1600));
    expect(done, isFalse);

    await tester.pumpWidget(host(ready: true, onDone: () => done = true));
    await tester.pump();

    // The plane leaves first and the mark only fades over the exit's last 320ms, so at the
    // halfway point it is still fully opaque. That is the effect, not a stalled animation —
    // asserting a fade here would be asserting the wrong design.
    await tester.pump(const Duration(milliseconds: 450));
    expect(fade(tester), 1.0, reason: 'the plane is still on its way out');

    await tester.pump(const Duration(milliseconds: 250));
    expect(fade(tester), lessThan(1.0), reason: 'now the mark goes with it');

    await tester.pump(const Duration(milliseconds: 300));
    expect(done, isTrue);
  });

  testWidgets('with animations off it is simply there, and leaves when ready', (tester) async {
    var done = false;
    await tester.pumpWidget(host(ready: false, onDone: () => done = true, calm: true));
    await tester.pump();
    expect(find.byType(AgoLogoMotion), findsOneWidget);

    await tester.pumpWidget(host(ready: true, onDone: () => done = true, calm: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(done, isTrue, reason: 'no intro to wait for, so readiness is the only gate');
  });
}
