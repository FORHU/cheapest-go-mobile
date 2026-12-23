/// Cancelling a booking from Trips, as app-v2's booking page does it (`lib/hotel-cancel.ts` and
/// `CancellationModal.tsx`).
///
/// **The figure comes first.** The only thing a traveller is deciding on is what they get back,
/// so nothing is cancelled until api-v2 has said what that is — from the terms recorded when they
/// booked, by the same engine that will decide the cancellation.
///
/// **A hotel preview is true now, not later.** A penalty tier can begin while the sheet is open,
/// so confirming reads the preview again and, if what they would receive has moved, stops and
/// shows the new figure instead of acting ([confirmHotelCancellation]).
///
/// The two products are addressed differently, as on the web: a stay by its **reference**
/// (`booking_id`), a flight by its row **id**.
library;

import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// What cancelling a stay would give back, as `GET /hotels/bookings/:reference/cancel-preview`
/// answers.
class CancelPreview {
    const CancelPreview({
        required this.cancellable,
        required this.reason,
        required this.paidAmount,
        required this.refundAmount,
        required this.penaltyAmount,
        required this.currency,
        required this.refundType,
        required this.deadline,
    });

    final bool cancellable;

    /// `already_cancelled`, `refund_retry` or `not_cancellable`; null for an ordinary booking.
    final String? reason;
    final num paidAmount;
    final num refundAmount;
    final num penaltyAmount;
    final String currency;

    /// `full_refund`, `partial_refund` or `no_refund`.
    final String refundType;

    /// When these terms stop applying and worse ones begin. Null when nothing is ahead.
    final DateTime? deadline;

    bool get isRefundRetry => reason == 'refund_retry';

    static CancelPreview fromJson(Object? raw) {
        final body = raw is Map ? raw : const {};
        final data = body['data'];
        if (data is! Map || data['refund'] is! Map) {
            throw const FormatException('The cancellation terms were not understood.');
        }
        Map at(String key) => data[key] is Map ? data[key] as Map : const {};
        num amount(Map m) => m['amount'] as num? ?? 0;
        final refund = at('refund');
        final deadline = data['deadline']?.toString();
        return CancelPreview(
            cancellable: data['cancellable'] == true,
            reason: data['reason']?.toString(),
            paidAmount: amount(at('paid')),
            refundAmount: amount(refund),
            penaltyAmount: amount(at('penalty')),
            currency: (refund['currency'] ?? at('paid')['currency'] ?? 'USD').toString().toUpperCase(),
            refundType: (refund['type'] ?? 'no_refund').toString(),
            deadline: deadline == null ? null : DateTime.tryParse(deadline),
        );
    }

    /// Whether what the traveller would receive is no longer what they were shown.
    bool differsFrom(CancelPreview shown) =>
        refundAmount != shown.refundAmount ||
        refundType != shown.refundType ||
        currency != shown.currency;
}

/// How a stay's cancellation ended, by the status api-v2 answers with.
class HotelCancelResult {
    const HotelCancelResult(this.status);

    final String status;

    bool get refunded => status == 'cancelled_refunded';

    /// Cancelled, but the money did not go back and needs another attempt.
    bool get refundFailed => status == 'cancelled_refund_failed';
}

/// Either the stay was cancelled, or the figure moved and nothing was.
sealed class HotelCancellation {
    const HotelCancellation();
}

class HotelCancelled extends HotelCancellation {
    const HotelCancelled(this.result);
    final HotelCancelResult result;
}

class HotelCancelChanged extends HotelCancellation {
    const HotelCancelChanged(this.preview);
    final CancelPreview preview;
}

/// What cancelling a flight would give back, as `POST /flights/cancel-quote` answers.
class FlightCancelQuote {
    const FlightCancelQuote({
        required this.refundAmount,
        required this.penaltyAmount,
        required this.currency,
        required this.cancellationId,
        required this.alreadyCancelled,
        required this.manualOnly,
        required this.ok,
        this.error,
    });

    final num refundAmount;
    final num penaltyAmount;
    final String? currency;
    final String? cancellationId;

    /// Cancelled at the supplier already — its dashboard, or the airline — and settled.
    final bool alreadyCancelled;

    /// Online cancellation is not supported for this booking: support does it.
    final bool manualOnly;
    final bool ok;
    final String? error;

    factory FlightCancelQuote.fromJson(Object? raw) {
        final body = raw is Map ? raw : const {};
        return FlightCancelQuote(
            refundAmount: body['refundAmount'] as num? ?? 0,
            penaltyAmount: body['penaltyAmount'] as num? ?? 0,
            currency: body['refundCurrency']?.toString().toUpperCase(),
            cancellationId: body['cancellationId']?.toString(),
            alreadyCancelled: body['alreadyCancelled'] == true,
            manualOnly: body['requiresManualCancellation'] == true,
            ok: body['success'] == true,
            error: body['error']?.toString(),
        );
    }
}

/// How a flight cancellation ended. `POST /flights/cancel-booking` answers 200 whether or not
/// the airline agreed, so the status is the answer — V2's `cancelOutcome`.
enum FlightCancelOutcome { cancelled, refundPending, refunded, refundFailed, refused, manualOnly }

FlightCancelOutcome flightCancelOutcome(Object? raw) {
    final body = raw is Map ? raw : const {};
    switch (body['status']?.toString()) {
        case 'cancel_failed':
            return body['requiresManualCancellation'] == true
                ? FlightCancelOutcome.manualOnly
                : FlightCancelOutcome.refused;
        case 'refund_failed':
            return FlightCancelOutcome.refundFailed;
        case 'refund_pending':
            return FlightCancelOutcome.refundPending;
        case 'refunded':
            return FlightCancelOutcome.refunded;
        default:
            return FlightCancelOutcome.cancelled;
    }
}

/// A stay still going ahead, or one whose refund failed — which cancelling again retries.
bool hotelCancellable(String status) =>
    const {'confirmed', 'pending', 'cancelled_refund_failed'}.contains(status);

/// A flight still going ahead — what api-v2's `cancel-booking` accepts, bar its retries.
bool flightCancellable(String status) => const {
    'confirmed', 'ticketed', 'booked', 'pnr_created', 'awaiting_ticket', 'cancel_failed',
}.contains(status);

class BookingCancel {
    BookingCancel({HttpClientAdapter? client}) : _client = client ?? HttpClientAdapter();

    final HttpClientAdapter _client;

    static const _signedIn = HttpRequestOptions(useMobileApiKey: true, requiresAuth: true);

    Future<CancelPreview> hotelPreview(String reference) async {
        final res = await _client.get(
            '/api/v2/hotels/bookings/${Uri.encodeComponent(reference)}/cancel-preview',
            options: _signedIn,
        );
        return CancelPreview.fromJson(res);
    }

    Future<HotelCancelResult> cancelHotel(String reference) async {
        final res = await _client.post('/api/v2/hotels/cancel', body: {'bookingRef': reference}, options: _signedIn);
        final data = res is Map ? res['data'] : null;
        return HotelCancelResult(data is Map ? (data['status'] ?? '').toString() : '');
    }

    /// Cancels, but only on the figure the traveller agreed to. A booking whose cancellation
    /// already happened and only the refund failed has nothing to compare: the cancel endpoint
    /// skips the supplier and retries the money.
    Future<HotelCancellation> confirmHotelCancellation(String reference, CancelPreview shown) async {
        if (shown.isRefundRetry) return HotelCancelled(await cancelHotel(reference));
        final fresh = await hotelPreview(reference);
        if (!fresh.cancellable || fresh.differsFrom(shown)) return HotelCancelChanged(fresh);
        return HotelCancelled(await cancelHotel(reference));
    }

    Future<FlightCancelQuote> flightQuote(String bookingId) async {
        final res = await _client.post('/api/v2/flights/cancel-quote', body: {'bookingId': bookingId}, options: _signedIn);
        return FlightCancelQuote.fromJson(res);
    }

    Future<FlightCancelOutcome> cancelFlight(String bookingId, {String? cancellationId}) async {
        final res = await _client.post(
            '/api/v2/flights/cancel-booking',
            body: {'bookingId': bookingId, 'cancellationId': ?cancellationId},
            options: _signedIn,
        );
        return flightCancelOutcome(res);
    }

    /// Asks api-v2 to check the flight with the supplier while its page is open: a flight can be
    /// cancelled at the supplier or by the airline, and the webhook that says so can be late.
    /// True when the stored booking changed. Quiet on failure — the stored status stands.
    Future<bool> refreshFlightStatus(String bookingId) async {
        try {
            final res = await _client.post('/api/v2/flights/refresh-status', body: {'bookingId': bookingId}, options: _signedIn);
            return res is Map && res['changed'] == true;
        } catch (_) {
            return false;
        }
    }
}

/// The app's instance. Replaced in tests.
BookingCancel bookingCancel = BookingCancel();
