import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheapest_go_mobile/features/auth/views/register_view.dart';
import 'package:cheapest_go_mobile/shared/components/auth_form_widgets.dart';

import '../../test_helpers.dart';

void main() {
  testWidgets('sign-up validates confirmation and each eye controls only its own field', (tester) async {
    await pumpScreen(tester, const RegisterView());
    final fields = find.byType(AuthPasswordField);
    final password = find.descendant(of: fields.first, matching: find.byType(TextField));
    final confirm = find.descendant(of: fields.last, matching: find.byType(TextField));
    await tester.enterText(password, 'Example123');
    await tester.enterText(confirm, 'Different123');
    final form = tester.state<FormState>(find.byType(Form));
    expect(form.validate(), isFalse);
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
    final eye = find.descendant(of: fields.last, matching: find.byType(IconButton));
    await tester.ensureVisible(eye);
    await tester.tap(eye);
    await tester.pump();
    expect(tester.widget<TextField>(confirm).obscureText, isFalse);
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.tap(eye);
    await tester.pump();
    expect(tester.widget<TextField>(confirm).obscureText, isTrue);
  });
}
