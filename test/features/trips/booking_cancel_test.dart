import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/app/theme/app_theme.dart';
import 'package:cheapest_go_mobile/features/trips/api/booking_cancel.dart';
import 'package:cheapest_go_mobile/features/trips/api/bookings_source.dart';
import 'package:cheapest_go_mobile/features/trips/models/trip_booking.dart';
import 'package:cheapest_go_mobile/features/trips/views/booking_detail_view.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// Cancelling from Trips, as V2's booking page does it: the refund quoted first, checked again
/// before acting, and nothing cancelled on a figure the traveller did not see.
void main() {
  final t = lookupAppLocalizations(const Locale('en'));

  tearDown(() => bookingCancel = BookingCancel());

  group('the wire', () {
    test('a preview reads paid, fee, refund and the deadline', () {
      final p = CancelPreview.fromJson(_preview(refund: 120));
      expect(p.cancellable, isTrue);
      expect(p.paidAmount, 150);
      expect(p.penaltyAmount, 30);
      expect(p.refundAmount, 120);
      expect(p.currency, 'USD');
      expect(p.refundType, 'partial_refund');
      expect(p.deadline, DateTime.parse('2026-12-28T00:00:00Z'));
    });

    test('a preview without a refund block is refused, not guessed at', () {
      expect(() => CancelPreview.fromJson({'data': {'cancellable': true}}), throwsFormatException);
    });

    test('a refusal from the airline is not reported as a cancellation', () {
      expect(flightCancelOutcome({'status': 'cancel_failed'}), FlightCancelOutcome.refused);
      expect(flightCancelOutcome({'status': 'cancel_failed', 'requiresManualCancellation': true}),
          FlightCancelOutcome.manualOnly);
      expect(flightCancelOutcome({'status': 'refund_pending'}), FlightCancelOutcome.refundPending);
      expect(flightCancelOutcome({'status': 'refunded'}), FlightCancelOutcome.refunded);
      expect(flightCancelOutcome({'status': 'refund_failed'}), FlightCancelOutcome.refundFailed);
      expect(flightCancelOutcome({'status': 'cancelled'}), FlightCancelOutcome.cancelled);
    });

    test('which bookings can be cancelled', () {
      expect(hotelCancellable('confirmed'), isTrue);
      expect(hotelCancellable('cancelled_refund_failed'), isTrue);
      expect(hotelCancellable('cancelled_refunded'), isFalse);
      expect(flightCancellable('ticketed'), isTrue);
      expect(flightCancellable('cancelled'), isFalse);
    });
  });

  group('confirming checks the figure again', () {
    test('a refund that moved cancels nothing', () async {
      final api = _Api(previews: [_preview(refund: 90)]);
      final shown = CancelPreview.fromJson(_preview(refund: 120));
      final outcome = await BookingCancel(client: api).confirmHotelCancellation('CG-1', shown);

      expect(outcome, isA<HotelCancelChanged>());
      expect((outcome as HotelCancelChanged).preview.refundAmount, 90);
      expect(api.posts, isEmpty);
    });

    test('the same refund goes ahead', () async {
      final api = _Api(previews: [_preview(refund: 120)], cancelStatus: 'cancelled_refunded');
      final shown = CancelPreview.fromJson(_preview(refund: 120));
      final outcome = await BookingCancel(client: api).confirmHotelCancellation('CG-1', shown);

      expect(outcome, isA<HotelCancelled>());
      expect((outcome as HotelCancelled).result.refunded, isTrue);
      expect(api.posts.single.$1, '/api/v2/hotels/cancel');
      expect(api.posts.single.$2, {'bookingRef': 'CG-1'});
    });

    test('a refund retry has nothing to compare and goes straight to the money', () async {
      final api = _Api(previews: const [], cancelStatus: 'cancelled_refunded');
      final shown = CancelPreview.fromJson(_preview(refund: 120, reason: 'refund_retry'));
      await BookingCancel(client: api).confirmHotelCancellation('CG-1', shown);

      expect(api.gets, isEmpty);
      expect(api.posts, hasLength(1));
    });
  });

  group('on the booking page', () {
    testWidgets('a stay offers Cancel Booking, quotes the refund, and cancels on it', (tester) async {
      final api = _Api(previews: [_preview(refund: 120), _preview(refund: 120)], cancelStatus: 'cancelled_refunded');
      bookingCancel = BookingCancel(client: api);
      bookingsSource = _Source([_hotel()]);
      await _pump(tester, BookingDetailView(bookingId: _hotel().id));

      await tester.scrollUntilVisible(find.text(t.trips_cancellationModal_cancelBooking), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(t.trips_cancellationModal_cancelBooking));
      await tester.pumpAndSettle();

      expect(find.text(t.trips_hotelCancel_title), findsOneWidget);
      expect(find.text(t.trips_hotelCancel_partialRefund), findsOneWidget);
      final confirm = find.textContaining('Cancel and get');
      expect(confirm, findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(find.text(t.trips_hotelCancel_doneRefunded), findsOneWidget);
      expect(api.posts.single.$1, '/api/v2/hotels/cancel');
    });

    testWidgets('a cancelled stay offers nothing to cancel, ask or send', (tester) async {
      bookingCancel = BookingCancel(client: _Api(previews: const []));
      bookingsSource = _Source([_hotel(status: 'cancelled_refunded')]);
      await _pump(tester, BookingDetailView(bookingId: _hotel().id));

      await tester.scrollUntilVisible(find.text(t.trips_sections_payment), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(t.trips_cancellationModal_cancelBooking), findsNothing);
      expect(find.text(t.trips_requestsForm_submit), findsNothing);
    });

    testWidgets('a flight is checked with the supplier once, and can be cancelled', (tester) async {
      final api = _Api(previews: const []);
      bookingCancel = BookingCancel(client: api);
      bookingsSource = _Source([_flight()]);
      await _pump(tester, BookingDetailView(bookingId: _flight().id));

      expect(api.posts.where((p) => p.$1 == '/api/v2/flights/refresh-status'), hasLength(1));
      await tester.scrollUntilVisible(find.text(t.trips_v2_refundNotice), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(t.trips_cancellationModal_cancelBooking), findsOneWidget);
    });
  });
}

Map<String, dynamic> _preview({required num refund, String? reason}) => {
  'success': true,
  'data': {
    'reference': 'CG-1',
    'cancellable': true,
    'reason': ?reason,
    'status': 'confirmed',
    'paid': {'amount': 150, 'currency': 'USD'},
    'refund': {'amount': refund, 'currency': 'USD', 'type': 'partial_refund', 'ratio': refund / 150},
    'penalty': {'amount': 150 - refund, 'currency': 'USD'},
    'deadline': '2026-12-28T00:00:00Z',
    'policy': 'Partial refund',
    'message': '',
  },
};

/// api-v2, answering previews in turn and recording what was posted.
class _Api implements HttpClientAdapter {
  _Api({required this.previews, this.cancelStatus = 'cancelled'});

  final List<Map<String, dynamic>> previews;
  final String cancelStatus;
  final gets = <String>[];
  final posts = <(String, Object?)>[];

  @override
  Future<dynamic> get(String url, {HttpRequestOptions? options}) async {
    final i = gets.length;
    gets.add(url);
    return previews[i.clamp(0, previews.length - 1)];
  }

  @override
  Future<dynamic> post(String url, {Object? body, HttpRequestOptions? options}) async {
    posts.add((url, body));
    if (url.endsWith('/hotels/cancel')) return {'success': true, 'data': {'status': cancelStatus}};
    if (url.endsWith('/refresh-status')) return {'status': 'ticketed', 'changed': false};
    return {'success': true};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Source implements BookingsSource {
  _Source(this.bookings);
  final List<TripBooking> bookings;

  @override
  Future<BookingsPage> myBookings() async => BookingsPage(bookings: bookings);
}

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: screen,
  ));
  await tester.pumpAndSettle();
}

HotelStayBooking _hotel({String status = 'confirmed'}) => HotelStayBooking(
  id: 'h1a2b3c4-0000-4000-8000-000000000002',
  reference: 'CG-1',
  status: status,
  propertyName: 'Lotte Hotel World Seoul',
  roomName: 'Deluxe Twin',
  checkIn: DateTime(2026, 12, 30),
  checkOut: DateTime(2027, 1, 2),
  adults: 2,
  holderFirstName: 'Maria',
  holderLastName: 'Santos',
  holderEmail: 'maria@example.com',
  totalPaid: 150,
  currency: 'USD',
  searchText: '',
);

FlightTripBooking _flight() => FlightTripBooking(
  id: 'f1a2b3c4-0000-4000-8000-000000000001',
  reference: 'CG-FL1234',
  pnr: '3XXNT3',
  status: 'ticketed',
  totalPaid: 5120,
  chargedPrice: 5120,
  currency: 'PHP',
  searchText: '',
  provider: 'duffel',
  segments: const [],
  passengers: const [],
);
