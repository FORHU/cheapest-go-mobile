import 'package:cheapest_go_mobile/features/auth/views/login_view.dart';
import 'package:cheapest_go_mobile/shared/components/airanggo_wordmark.dart';
import 'package:cheapest_go_mobile/shared/components/language_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test_helpers.dart';

void main() {
  testWidgets('the sign-in screen shows a single wordmark in the top bar', (tester) async {
    await pumpScreen(tester, const LoginView());

    expect(tester.widget<AppBar>(find.byType(AppBar)).title, isA<AirangGoWordmark>());
    final mark = find.byType(AirangGoWordmark);
    expect(mark, findsOneWidget);
    final shopro = find.image(const AssetImage('assets/images/shopro_wordmark_light.png'));
    final logo = find.descendant(of: mark, matching: find.byType(Image)).first;
    final asset = tester.widget<Image>(logo).image as ResizeImage;
    expect((asset.imageProvider as AssetImage).assetName, 'assets/images/brand/airanggo-wordmark-light.png');
    expect(tester.getSize(shopro), const Size(84, 21));
    expect(tester.getRect(shopro).width, greaterThan(56));

    tester.view.physicalSize = Size(320, 640) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(tester.getRect(shopro).right, lessThan(tester.getRect(find.byType(LanguageAction)).left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the dark sign-in header uses both dark-background assets', (tester) async {
    await pumpScreen(tester, const LoginView(), theme: ThemeData.dark());
    final images = find.descendant(of: find.byType(AirangGoWordmark), matching: find.byType(Image));
    final asset = tester.widget<Image>(images.first).image as ResizeImage;
    expect((asset.imageProvider as AssetImage).assetName, 'assets/images/brand/airanggo-wordmark-dark.png');
    expect(find.image(const AssetImage('assets/images/shopro_wordmark_dark.png')), findsOneWidget);
  });
}
