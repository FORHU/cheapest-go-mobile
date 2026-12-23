import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/auth/components/google_auth_button.dart';
import 'package:cheapest_go_mobile/features/auth/views/register_view.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';

import '../../test_helpers.dart';

/// Register, against V2's register form: the agreement line under the button, and a way back
/// to sign-in.
void main() {
  testWidgets('shows the agreement with Terms and Privacy, and a sign-in link', (tester) async {
    await pumpScreen(tester, const RegisterView());

    final agreement = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText() == 'By signing up you agree to our Terms and Privacy Policy.',
    );
    expect(agreement, findsOneWidget);

    // Both document names are tappable.
    final spans = <TextSpan>[];
    (tester.widget<RichText>(agreement).text as TextSpan).visitChildren((s) {
      if (s is TextSpan && s.recognizer is TapGestureRecognizer) spans.add(s);
      return true;
    });
    expect(spans.map((s) => s.text), ['Terms', 'Privacy Policy']);

    expect(find.text('Already have an account?'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('offers Google sign-up only when the build can sign in with Google', (tester) async {
    await pumpScreen(tester, const RegisterView());

    expect(
      find.byType(GoogleAuthButton),
      env.googleServerClientId.isEmpty ? findsNothing : findsOneWidget,
    );
  });

  testWidgets('the Google button carries the screen\'s own words', (tester) async {
    await pumpScreen(
      tester,
      GoogleAuthButton(label: 'Sign up with Google', enabled: true, onPressed: () {}),
    );
    expect(find.text('Sign up with Google'), findsOneWidget);
  });
}
