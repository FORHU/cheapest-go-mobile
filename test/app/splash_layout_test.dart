import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/app/app.dart';
import 'package:cheapest_go_mobile/app/router/auth_gate.dart';
import 'package:cheapest_go_mobile/shared/brand/ago_logo_motion.dart';

/// The splash draws the mark, and draws it moving.
///
/// It used to draw nothing. Android shows the launcher icon itself while the app starts —
/// `windowSplashScreenAnimatedIcon` from API 31, `@drawable/launch_background` before it — so
/// a still mark here was the brand a second time. One was drawn here once, matched to the
/// launch window at 108dp on the theory that identical frames hand over invisibly. On an
/// Android 16 handset they did not: the system scales its icon into a 240dp canvas, so its
/// pass was large and soft and this one small and sharp, and the two read as the logo twice.
///
/// That finding was about a still, and it still holds for a still. A mark that assembles is
/// not a second portrait of the first — there is no repeated frame for the eye to catch — and
/// it answers the thing a spinner could not, which is whose app is being waited for.
///
/// What carries over unchanged: the background is the same white the launch window is painted,
/// because a white that does not change is what makes the handover invisible; the mark is
/// centred; and it is vector, so unlike the old raster attempt it is sharp at every density.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The state a launch starts in, since the notifier is global and an earlier test may
    // have left it cleared.
    splashHold.value = true;
  });

  testWidgets('the splash draws the animated mark, centred on the launch window white',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const CheapestGoApp());
    await tester.pump();

    final mark = find.byType(AgoLogoMotion);
    expect(mark, findsOneWidget);

    expect(
      find.byType(Image),
      findsNothing,
      reason: 'the mark is vector — a raster one was what went soft against the system icon',
    );

    // Centred, so the one thing on the screen is where the eye already is.
    expect(tester.getCenter(mark), tester.getCenter(find.byType(MaterialApp)));

    // The same white the launch window is painted. A different one here would be the flash
    // the launch window exists to prevent.
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFFFFFFFF));

    // While it is on screen it holds the gate, or the router would take it away mid-flight.
    expect(splashHold.value, isTrue);

    await tester.pumpWidget(const SizedBox());
    expect(splashHold.value, isFalse, reason: 'the hold goes with the screen');
  });
}
