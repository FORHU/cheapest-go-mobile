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
    final shopro = find.descendant(of: mark, matching: find.byType(Image));
    expect(tester.getSize(shopro), const Size(84, 21));
    expect(tester.getRect(shopro).width, greaterThan(56));

    tester.view.physicalSize = Size(320, 640) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(tester.getRect(shopro).right, lessThan(tester.getRect(find.byType(LanguageAction)).left));
    expect(tester.takeException(), isNull);
  });
}
