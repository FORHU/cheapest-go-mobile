import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/features/auth/stores/auth_store.dart';
import 'package:cheapest_go_mobile/features/hotels/api/checkout_api.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_checkout_view.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/payments/payment_gateway.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';

import '../../test_helpers.dart';
import '../checkout_fakes.dart';

/// The hotel checkout pieces V2 has and mobile lacked until now: each guest by name, each
/// child's age, the price-moved prompt, the duplicate-booking alert and the front-desk details
/// on the confirmation (app-v2 `hotel-guest-form.ts`, `booking-state-panels.tsx`,
/// `hotel-confirmed-screen.tsx`).
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tripSearchStore
      ..setAirport('MNL')
      ..setMode(SearchMode.stays)
      ..setAdults(2)
      ..setChildren(0);
    await authStore.signInDemo();
  });

  tearDown(() {
    checkoutApi = CheckoutApi();
    paymentGateway = const StripePaymentGateway();
    tripSearchStore.setChildren(0);
  });

  Future<void> fillHolderAndGuest(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(TextFormField, 'e.g. John'), 'Juan');
    await tester.enterText(find.widgetWithText(TextFormField, 'e.g. Doe'), 'Dela Cruz');
    await tester.enterText(find.widgetWithText(TextFormField, 'e.g. johndoe@gmail.com'), 'juan@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'First name').first, 'Maria');
    await tester.enterText(find.widgetWithText(TextFormField, 'Last name').first, 'Dela Cruz');
  }

  Future<void> continueToPayment(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Continue to payment'));
    await tester.tap(find.text('Continue to payment'));
    await tester.pumpAndSettle();
  }

  testWidgets('the second adult has to be named before paying', (tester) async {
    checkoutApi = FakeCheckoutApi();
    paymentGateway = FakePaymentGateway();
    await pumpApp(tester, location: '/checkout?hotel=mnl-t3-garden&room=twin');
    await tester.pumpAndSettle();

    expect(find.text('GUEST 2'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'e.g. John'), 'Juan');
    await tester.enterText(find.widgetWithText(TextFormField, 'e.g. Doe'), 'Dela Cruz');
    await tester.enterText(find.widgetWithText(TextFormField, 'e.g. johndoe@gmail.com'), 'juan@example.com');
    await continueToPayment(tester);

    expect(find.text('Payment Details'), findsNothing);
    expect(find.text('First name is required'), findsOneWidget);
  });

  testWidgets('a child needs an age from 0 to 17, and it travels with the booking', (tester) async {
    tripSearchStore.setChildren(1);
    final api = FakeCheckoutApi();
    checkoutApi = api;
    paymentGateway = FakePaymentGateway();
    await pumpApp(tester, location: '/checkout?hotel=mnl-t3-garden&room=twin');
    await tester.pumpAndSettle();

    expect(find.text('CHILD 1'), findsOneWidget);
    await fillHolderAndGuest(tester);
    await tester.enterText(find.widgetWithText(TextFormField, '0–17'), '18');
    await continueToPayment(tester);
    expect(find.text('Enter an age from 0 to 17'), findsOneWidget);
    expect(find.text('Payment Details'), findsNothing);

    // An infant is a real answer, not an absent one.
    await tester.enterText(find.widgetWithText(TextFormField, '0–17'), '0');
    await continueToPayment(tester);
    expect(find.text('Payment Details'), findsOneWidget);

    await tester.tap(find.textContaining('Pay ₱'));
    await tester.pumpAndSettle();
    expect(api.sent['createPayment']!['guests'], [
      {'firstName': 'Juan', 'lastName': 'Dela Cruz'},
      {'firstName': 'Maria', 'lastName': 'Dela Cruz'},
      {'firstName': '', 'lastName': '', 'age': 0},
    ]);
  });

  testWidgets('the phone goes with its dial code', (tester) async {
    final api = FakeCheckoutApi();
    checkoutApi = api;
    paymentGateway = FakePaymentGateway();
    await pumpApp(tester, location: '/checkout?hotel=mnl-t3-garden&room=twin');
    await tester.pumpAndSettle();

    await fillHolderAndGuest(tester);
    // The brand's own country to start with, as V2's form does: Korea on AirangGo.
    expect(find.text(brandDialCode), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(3), '12');
    await continueToPayment(tester);
    expect(find.text('Phone number must contain digits only'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(3), '9171234567');
    await continueToPayment(tester);
    await tester.tap(find.textContaining('Pay ₱'));
    await tester.pumpAndSettle();
    expect(api.sent['createPayment']!['holderPhone'], '$brandDialCode 9171234567');
  });

  testWidgets('a price that moved is agreed to before anything else', (tester) async {
    checkoutApi = FakeCheckoutApi(
      prebook: prebookBody(priceChange: {'previous': 11000, 'current': 12000, 'currency': 'PHP', 'direction': 'up'}),
    );
    paymentGateway = FakePaymentGateway();
    await pumpApp(tester, location: '/checkout?hotel=mnl-t3-garden&room=twin');
    await tester.pumpAndSettle();

    expect(find.text('The price has changed'), findsOneWidget);
    expect(find.text('This room now costs more than when you chose it.'), findsOneWidget);
    expect(find.text('₱11,000'), findsOneWidget);
    expect(find.text('₱12,000'), findsOneWidget);

    await fillHolderAndGuest(tester);
    await continueToPayment(tester);
    expect(find.text('Payment Details'), findsNothing);

    await tester.ensureVisible(find.text('Continue at the new price'));
    await tester.tap(find.text('Continue at the new price'));
    await tester.pumpAndSettle();
    expect(find.text('The price has changed'), findsNothing);
    await continueToPayment(tester);
    expect(find.text('Payment Details'), findsOneWidget);
  });

  testWidgets('a second booking at the same hotel is refused with the way to the first', (tester) async {
    checkoutApi = FakeCheckoutApi(
      createPaymentError: ApiError(
        'You already have a booking for these dates.',
        status: 409,
        code: 'DUPLICATE_BOOKING',
        body: {'error': 'DUPLICATE_BOOKING', 'existingBookingId': 'CG-OLD01'},
      ),
    );
    final gateway = FakePaymentGateway();
    paymentGateway = gateway;
    await pumpApp(tester, location: '/checkout?hotel=mnl-t3-garden&room=twin');
    await tester.pumpAndSettle();

    await fillHolderAndGuest(tester);
    await continueToPayment(tester);
    await tester.tap(find.textContaining('Pay ₱'));
    await tester.pumpAndSettle();

    expect(find.text('You already have a booking at Terminal 3 Garden Hotel for overlapping dates.'), findsOneWidget);
    expect(find.text('View existing booking'), findsOneWidget);
    expect(gateway.presented, isFalse);
  });

  testWidgets('the confirmation carries what the front desk asks for', (tester) async {
    checkoutApi = FakeCheckoutApi(confirm: {
      'success': true,
      'data': {
        'bookingId': 'CG-ABC12',
        'status': 'confirmed',
        'supplierReference': 'HTL-889911',
        'propertyPhone': '+63 2 8888 0000',
        'checkInTime': '14:00',
        'checkOutTime': '12:00',
        'board': 'Breakfast included',
        'guestNames': ['Juan Dela Cruz', 'Maria Dela Cruz'],
        'policySummary': 'Free cancellation until Dec 20',
      },
    });
    paymentGateway = FakePaymentGateway();
    await pumpApp(tester, location: '/checkout?hotel=mnl-t3-garden&room=twin');
    await tester.pumpAndSettle();

    await fillHolderAndGuest(tester);
    await continueToPayment(tester);
    await tester.tap(find.textContaining('Pay ₱'));
    await tester.pumpAndSettle();

    expect(find.text('Hotel reference'), findsOneWidget);
    expect(find.text('HTL-889911'), findsOneWidget);
    expect(find.text('The property knows your booking by this number.'), findsOneWidget);
    expect(find.text('from 14:00'), findsOneWidget);
    expect(find.text('until 12:00'), findsOneWidget);
    expect(find.text('+63 2 8888 0000'), findsOneWidget);
    expect(find.text('Breakfast included'), findsOneWidget);
    expect(find.text('Juan Dela Cruz, Maria Dela Cruz'), findsOneWidget);
    expect(find.text('Free cancellation until Dec 20'), findsOneWidget);
    // The stamp's English literal is gone with the stamp.
    expect(find.text('PAID'), findsNothing);
  });

  test('a front-desk phone is dialled only when it has digits', () {
    expect(dialable('+63 (2) 8888-0000'), '+63288880000');
    expect(dialable('Call reception'), '');
  });

  test('desk details are absent, not blank, when the server sends none', () {
    expect(DeskDetails.from({'bookingId': 'CG-1', 'status': 'confirmed'}), isNull);
    expect(DeskDetails.from({'supplierReference': 'X1'})?.supplierReference, 'X1');
    final outcome = ConfirmOutcome.fromStatus({'reference': 'CG-1', 'status': 'CONFIRMED', 'checkInTime': '15:00'});
    expect(outcome.desk?.checkInTime, '15:00');
  });

  test('a child age is 0 to 17, written as one or two digits', () {
    expect(validChildAge('0'), isTrue);
    expect(validChildAge('17'), isTrue);
    expect(validChildAge('18'), isFalse);
    expect(validChildAge(''), isFalse);
    expect(validChildAge('3.5'), isFalse);
  });
}
