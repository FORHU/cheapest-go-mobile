import 'package:cheapest_go_mobile/features/auth/views/login_view.dart';
import 'package:cheapest_go_mobile/shared/components/airanggo_wordmark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test_helpers.dart';

void main() {
  testWidgets('the sign-in screen shows a single wordmark in the top bar', (tester) async {
    await pumpScreen(tester, const LoginView());

    expect(tester.widget<AppBar>(find.byType(AppBar)).title, isA<AirangGoWordmark>());
    expect(find.byType(AirangGoWordmark), findsOneWidget);
  });
}
