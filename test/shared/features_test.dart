import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/shared/flags/features.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';

/// Which builds sell golf.
///
/// The rule has one dangerous direction. Golf is finished and looks finished, so a build that
/// shows it by mistake does not look broken — it looks like something on sale that nobody
/// meant to sell, and the way anyone finds out is a customer trying to book a tee time.
///
/// The counterpart on the web is `golfVisible()` in app-v2, which answers the same question
/// from `NEXT_PUBLIC_SHOW_GOLF`. The two have to agree.
void main() {
  test('a production build does not', () {
    expect(golfVisibleIn(AppEnvironment.production), isFalse);
  });

  test('a staging build does — that is where we look at it', () {
    expect(golfVisibleIn(AppEnvironment.staging), isTrue);
  });

  test('so does a development build, without configuring anything', () {
    expect(golfVisibleIn(AppEnvironment.development), isTrue);
  });

  /// Production is the only environment that hides it, so a new one added later shows golf
  /// until somebody decides otherwise — which is the right way round for a rule about what
  /// we sell: a deliberate decision, not an accident of an enum gaining a value.
  test('production is the only environment that hides it', () {
    final hidden = AppEnvironment.values.where((e) => !golfVisibleIn(e));
    expect(hidden, [AppEnvironment.production]);
  });

  group('airport lounges', () {
    test('a build that says nothing hides them in production alone, as the web does', () {
      expect(loungesVisibleIn(AppEnvironment.production, ''), isFalse);
      expect(loungesVisibleIn(AppEnvironment.staging, ''), isTrue);
    });

    test('a build that says so is taken at its word', () {
      expect(loungesVisibleIn(AppEnvironment.production, 'true'), isTrue);
      expect(loungesVisibleIn(AppEnvironment.staging, 'false'), isFalse);
    });
  });
}
