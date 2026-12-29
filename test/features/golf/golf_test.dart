import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cheapest_go_mobile/features/auth/stores/auth_store.dart';
import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/views/golf_booking_view.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/payments/payment_gateway.dart';

import '../../test_helpers.dart';
import '../checkout_fakes.dart';
import 'golf_fakes.dart';

/// Golf from the list to a booking, against api-v2's own shapes.
void main() {
  late FakeGolfApi api;
  final original = golfApi;
  final gateway = paymentGateway;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    golfApi = api = FakeGolfApi();
    await authStore.signInDemo();
  });
  tearDown(() {
    golfApi = original;
    paymentGateway = gateway;
  });

  Future<void> show(WidgetTester tester, Finder what) async {
    await tester.scrollUntilVisible(what, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  testWidgets('the list narrows to a country', (tester) async {
    await pumpApp(tester, location: '/golf');
    expect(find.text('2 courses'), findsOneWidget);
    await tester.ensureVisible(find.text('Philippines'));
    await tester.tap(find.text('Philippines'));
    await tester.pumpAndSettle();
    expect(api.asked.last, 'courses:Philippines');
    expect(find.text('1 course in Philippines'), findsOneWidget);
  });

  testWidgets('a course: pick a party, a day and a time, and go to the checkout', (tester) async {
    await pumpApp(tester, location: '/golf/bayshore');
    // No day asked for: api-v2 answers with its first that has one.
    expect(api.asked, contains('times:null:2'));
    await show(tester, find.text('Pick a time to book it.'));

    // The last spot is no use to two.
    await tester.ensureVisible(find.textContaining('6:40 AM'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('4:30 PM'));
    await tester.pumpAndSettle();
    expect(api.asked.where((a) => a.startsWith('quote')), isEmpty);

    await tester.tap(find.textContaining('6:40 AM'));
    await tester.pumpAndSettle();
    expect(api.asked.last, 'quote:early:2:{}');
    await show(tester, find.text('Book'));
    expect(find.text('₩185,000'), findsOneWidget);

    await tester.tap(find.text('Book'));
    await tester.pumpAndSettle();
    expect(find.text('Book your tee time'), findsOneWidget);
    expect(find.text('6:40 AM'), findsOneWidget);
  });

  testWidgets('a day with no tee times cannot be picked, and one with some can', (tester) async {
    await pumpApp(tester, location: '/golf/bayshore');
    await show(tester, find.byKey(const ValueKey('day-2099-03-03')));
    await tester.tap(find.byKey(const ValueKey('day-2099-03-03')));
    await tester.pumpAndSettle();
    expect(api.asked.last, 'times:null:2');
    await tester.tap(find.byKey(const ValueKey('day-2099-03-04')));
    await tester.pumpAndSettle();
    expect(api.asked.last, 'times:2099-03-04:2');
  });

  group('checkout', () {
    const checkout = '/golf/bayshore/book?teeTime=early&players=2&date=2099-03-02';

    Future<void> fill(WidgetTester tester) async {
      await show(tester, find.byKey(const ValueKey('golf-name')));
      await tester.enterText(find.byKey(const ValueKey('golf-name')), 'Clyde A');
      await show(tester, find.byKey(const ValueKey('golf-phone')));
      await tester.enterText(find.byKey(const ValueKey('golf-phone')), '1012345678');
      await show(tester, find.text('Player 2'));
      await tester.enterText(find.widgetWithText(TextField, 'Player 2'), ' Sam ');
      await show(tester, find.text('Continue to payment'));
    }

    testWidgets('needs a phone number, then takes the spots, the card, and shows the request', (tester) async {
      paymentGateway = FakePaymentGateway();
      await pumpApp(tester, location: checkout);
      await show(tester, find.byTooltip('Add one: Golf cart'));
      await tester.tap(find.byTooltip('Add one: Golf cart'));
      await tester.pumpAndSettle();
      expect(api.asked.last, 'quote:early:2:{cart: 1}');

      await show(tester, find.text('Continue to payment'));
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(api.sent, isNull);

      await fill(tester);
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(api.sent, containsPair('contactPhone', '+82 1012345678'));
      expect(api.sent, containsPair('playerNames', ['Sam']));
      expect(api.sent, containsPair('extras', {'cart': 1}));
      expect(api.sent, containsPair('shownTotal', 205000));
      expect(find.byType(GolfBookingView), findsOneWidget);
      expect(find.text('We’re checking with the course'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a price that moved is shown before anything is charged', (tester) async {
      paymentGateway = FakePaymentGateway();
      api.startThrows = ApiError('moved', status: 409, code: 'PRICE_CHANGED', body: priceJson(199000));
      await pumpApp(tester, location: checkout);
      await fill(tester);
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(find.byType(GolfBookingView), findsNothing);
      expect(find.textContaining('has just changed'), findsOneWidget);
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(api.sent, containsPair('shownTotal', 199000));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a tee time that went says so and charges nothing', (tester) async {
      api.startThrows = ApiError('few', status: 409, code: 'NOT_ENOUGH_SPOTS', body: {'spotsLeft': 1});
      await pumpApp(tester, location: checkout);
      await fill(tester);
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(find.text('This tee time is no longer available'), findsOneWidget);
      expect(find.text('Only 1 spot is left on this tee time. Nothing was charged.'), findsOneWidget);
    });

    testWidgets('a declined card keeps the spots and offers the card again', (tester) async {
      paymentGateway = FakePaymentGateway(declineWith: 'No');
      await pumpApp(tester, location: checkout);
      await fill(tester);
      await tester.tap(find.text('Continue to payment'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('couldn’t be authorised'), findsOneWidget);
      expect(find.textContaining('Your spots are held for'), findsOneWidget);
      expect(find.textContaining('Request this tee time'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('a booking', () {
    testWidgets('moves on by itself once the card is through', (tester) async {
      api.statuses = ['held', 'requested'];
      await pumpApp(tester, location: '/golf/bookings/CG-GOLF1');
      expect(find.text('Waiting for your payment'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('We’re checking with the course'), findsOneWidget);
      // On the course's clock, and said to be.
      expect(find.textContaining('(Lapu-Lapu time)'), findsWidgets);
    });

    testWidgets('is cancelled only after saying what comes back', (tester) async {
      api.statuses = ['confirmed'];
      await pumpApp(tester, location: '/golf/bookings/CG-GOLF1');
      expect(find.text('You’re booked'), findsOneWidget);
      await show(tester, find.text('Cancel booking'));
      await tester.tap(find.text('Cancel booking'));
      await tester.pumpAndSettle();
      await show(tester, find.text('Yes, cancel it'));
      expect(find.textContaining('You’ll get ₩185,000 back'), findsOneWidget);
      expect(api.asked.where((a) => a.startsWith('cancel')), isEmpty);
      await tester.tap(find.text('Yes, cancel it'));
      await tester.pumpAndSettle();
      expect(api.asked, contains('cancel:CG-GOLF1'));
      await tester.drag(find.byType(ListView), const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text('This booking is cancelled'), findsOneWidget);
      expect(find.textContaining('We’ve refunded ₩185,000'), findsOneWidget);
    });
  });
}
