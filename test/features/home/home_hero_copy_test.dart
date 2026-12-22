import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/app/theme/app_theme.dart';
import 'package:cheapest_go_mobile/features/home/views/home_view.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';

/// The line above the hero's headline, as V2 states it.
///
/// V2 rewrote it from "Hotels · Flights · Golf" to "Cheapest flights & hotels" when it made the
/// kicker part of its landing H1 (app-v2 #169). Mobile carries V2's string, not a copy of it, so
/// the hero has to keep reading the mirrored key: a hard-coded line here would quietly stop
/// following the website at the next pin bump.
///
/// The old line also named golf on every build, including the release build where golf is not
/// on sale and the Golf segment beside it is absent (ADR-0010). The hero is shown to everyone,
/// so it may not promise a product the build does not sell.
void main() {
    const locales = ['en', 'ja', 'ko', 'zh'];

    // Golf, in each locale's own word for it.
    const golf = ['golf', 'ゴルフ', '골프', '高尔夫'];

    String kicker(String locale) {
        final arb = jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, dynamic>;
        return arb['landing_journey_hero_kicker'] as String;
    }

    for (final locale in locales) {
        test('the $locale hero kicker does not offer golf', () {
            final line = kicker(locale).toLowerCase();
            for (final word in golf) {
                expect(line.contains(word), isFalse,
                    reason: '$locale kicker "$line" names golf, which a release build does not sell');
            }
        });
    }

    testWidgets("the hero shows V2's kicker", (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: AppTheme.light,
            home: const Scaffold(body: HomeView()),
        ));
        await tester.pump();

        final t = lookupAppLocalizations(const Locale('en'));
        expect(find.text(t.landing_journey_hero_kicker), findsOneWidget);
        expect(find.text('Hotels · Flights · Golf'), findsNothing);
    });
}
