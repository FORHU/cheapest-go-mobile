import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/trips/api/booking_actions.dart';
import 'package:cheapest_go_mobile/features/trips/api/booking_cancel.dart';
import 'package:cheapest_go_mobile/features/trips/api/bookings_source.dart';
import 'package:cheapest_go_mobile/features/trips/components/booking_card.dart';
import 'package:cheapest_go_mobile/features/trips/components/cancel_sheets.dart';
import 'package:cheapest_go_mobile/features/trips/components/travel_documents.dart';
import 'package:cheapest_go_mobile/features/trips/lib/travel_documents.dart';
import 'package:cheapest_go_mobile/features/trips/models/trip_booking.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/app_buttons.dart';
import 'package:cheapest_go_mobile/shared/errors/error_router.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_widgets.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// **Booking Details** — one booking, in full. See #42.
///
/// Found in the list rather than fetched on its own, as V2 does: `GET /bookings/:id` answers
/// with a hotel-only summary in another shape, and cards link by row id while that endpoint
/// looks up by reference. A traveller's own bookings are a short list.
///
/// What is here and what is not: everything the booking says, the policy it was made under,
/// the two changes that cannot damage a reservation — special requests, which api-v2 keeps
/// locally, and forwarding the confirmation — and cancelling, as V2's booking page offers it:
/// the refund is quoted first and checked again before anything is cancelled (see
/// `booking_cancel.dart`). #42 left cancelling out while the web's refund path was untried;
/// the web has since shipped it, and this follows.
class BookingDetailView extends StatefulWidget {
    const BookingDetailView({required this.bookingId, super.key});

    /// The row id, or a reference — both are in circulation, so both are matched.
    final String bookingId;

    @override
    State<BookingDetailView> createState() => _BookingDetailViewState();
}

class _BookingDetailViewState extends State<BookingDetailView> {
    Future<TripBooking?>? _load;

    @override
    void initState() {
        super.initState();
        // Assigned directly rather than through `_reload`: there is nothing on screen yet to
        // rebuild, and `setState` during `initState` is what the framework objects to.
        _load = _find();
    }

    /// Starts the lookup again and rebuilds once it is under way.
    ///
    /// A block body, not an arrow. `setState(() => _load = _find())` returns the value of the
    /// assignment — a `Future` — and Flutter rejects a callback that returns one outright,
    /// which took this screen down with a red error every time it opened.
    void _reload() {
        setState(() {
            _load = _find();
        });
    }

    /// Whether the supplier has been asked about this flight yet, since the page opened.
    bool _refreshed = false;

    Future<TripBooking?> _find() async {
        final booking = await findMyBooking(widget.bookingId);
        // A flight can be cancelled at the supplier or by the airline, and the webhook that says
        // so can be late. So, once while the page is open, api-v2 checks — and the page reads
        // the booking again if it changed. V2's booking page does the same.
        if (booking is FlightTripBooking && flightCancellable(booking.status) && !_refreshed) {
            _refreshed = true;
            bookingCancel.refreshFlightStatus(booking.id).then((changed) {
                if (changed && mounted) _reload();
            });
        }
        return booking;
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;

        return Scaffold(
            backgroundColor: c.background,
            appBar: AppBar(
                // Opaque, and separated once anything passes beneath it. See #61: with the
                // tint suppressed and no elevation, a panel heading scrolling under the bar
                // met the title with nothing between them and the two read as one smear.
                backgroundColor: c.background,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                shadowColor: Colors.transparent,
                bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(1),
                    child: Container(height: 1, color: c.border),
                ),
                leading: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: t.common_goBack,
                    onPressed: () => context.canPop() ? context.pop() : context.go('/trips'),
                ),
                title: Text(t.trips_bookingDetails, style: const TextStyle(fontSize: 18)),
            ),
            body: FutureBuilder<TripBooking?>(
                future: _load,
                builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                    }
                    final booking = snapshot.data;
                    if (booking == null) {
                        return Center(
                            child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                    t.trips_loadFailed_title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: c.textMuted),
                                ),
                            ),
                        );
                    }
                    return _Body(booking: booking, t: t, onChanged: _reload);
                },
            ),
        );
    }
}

/// Where the ticket numbers are, so the card's E-Ticket button can reach them.
final _passengersKey = GlobalKey();

class _Body extends StatelessWidget {
    const _Body({required this.booking, required this.t, required this.onChanged});

    final TripBooking booking;
    final AppLocalizations t;
    final VoidCallback onChanged;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;

        return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
                // The reference, in mono: the one thing on this page somebody reads aloud.
                Row(
                    children: [
                        Text('${AppLocalizations.of(context)!.trips_pages_ref} ', style: TextStyle(fontSize: 13, color: c.textMuted)),
                        SelectableText(
                            booking.reference,
                            style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.1,
                                color: c.textPrimary,
                            ),
                        ),
                    ],
                ),
                // A stay's confirmation screen (#50), the one it was booked on, is where its
                // reference is checked with the hotel. Stays only: it asks the hotel booking
                // status endpoint, which knows nothing of flights or tee times.
                if (booking is HotelStayBooking && booking.reference.isNotEmpty)
                    _StatusLink(reference: booking.reference),
                const SizedBox(height: 14),

                // The same card the list drew, without a link to the page it is already on.
                // E-Ticket stays, as V2 keeps it here: the ticket numbers are further down
                // this page, so it takes you to them rather than opening anything.
                BookingCard(
                    booking: booking,
                    onOpen: () {},
                    detail: true,
                    onETicket: () {
                        final target = _passengersKey.currentContext;
                        if (target != null) {
                            Scrollable.ensureVisible(
                                target,
                                duration: const Duration(milliseconds: 300),
                                alignment: 0.1,
                            );
                        }
                    },
                ),
                const SizedBox(height: 16),

                ...switch (booking) {
                    final HotelStayBooking b => _hotel(context, b),
                    final FlightTripBooking b => _flight(context, b),
                    final GolfTeeTimeBooking b => _golf(context, b),
                },

                _DocumentsPanel(booking: booking, t: t),

                // At the foot, as V2 puts it under the paperwork. A stay whose refund failed can
                // be "cancelled" again, which retries the money.
                if (booking case final HotelStayBooking b when hotelCancellable(b.status) && b.reference.isNotEmpty)
                    CancelBookingPanel(
                        label: b.status == 'cancelled_refund_failed'
                            ? t.trips_bookingCard_actions_retryRefund
                            : t.trips_cancellationModal_cancelBooking,
                        onPressed: () async {
                            final result = await showHotelCancelSheet(
                                context,
                                reference: b.reference,
                                propertyName: b.propertyName,
                            );
                            if (result != null) onChanged();
                        },
                    ),
                if (booking case final FlightTripBooking b when flightCancellable(b.status))
                    CancelBookingPanel(
                        label: t.trips_cancellationModal_cancelBooking,
                        note: t.trips_v2_refundNotice,
                        onPressed: () async {
                            final changed = await showFlightCancelSheet(
                                context,
                                bookingId: b.id,
                                originalAmount: b.chargedPrice ?? b.totalPaid,
                                currency: b.currency,
                            );
                            if (changed == true) onChanged();
                        },
                    ),
            ],
        );
    }

    // ── Hotel ─────────────────────────────────────────────────────────────────

    List<Widget> _hotel(BuildContext context, HotelStayBooking b) {
        final guests = [
            '${b.adults} ${b.adults == 1 ? 'adult' : 'adults'}',
            if (b.children > 0) '${b.children} ${b.children == 1 ? 'child' : 'children'}',
        ].join(', ');

        return [
            _Panel(
                title: t.trips_sections_stayDetails,
                icon: Icons.calendar_today_rounded,
                rows: [
                    _Row(t.trips_labels_checkIn, _long(b.checkIn)),
                    _Row(t.trips_labels_checkOut, _long(b.checkOut)),
                    _Row(t.trips_labels_duration,
                        b.nights == 1 ? t.trips_bookingCard_night(1) : t.trips_bookingCard_nights(b.nights)),
                    if (b.roomName.isNotEmpty) _Row(t.trips_labels_room, b.roomName),
                    _Row(t.trips_labels_guests, guests),
                ],
            ),
            if (b.holderName.isNotEmpty || b.holderEmail.isNotEmpty)
                _Panel(
                    title: t.trips_sections_guestInformation,
                    icon: Icons.person_outline_rounded,
                    rows: [
                        if (b.holderName.isNotEmpty) _Row(t.trips_labels_name, b.holderName),
                        if (b.holderEmail.isNotEmpty) _Row(t.trips_labels_email, b.holderEmail),
                    ],
                ),
            _CancellationPanel(booking: b, t: t),
            // Nothing left to ask the property for, or to send on, once the stay is not
            // happening. V2 drops both on a cancelled booking.
            if (!_isCancelled(b.status)) ...[
                _SpecialRequestsPanel(booking: b, t: t, onSaved: onChanged),
                _SharePanel(booking: b, t: t),
            ],
            _PaymentPanel(
                t: t,
                total: formatMoney(b.totalPaid, b.currency),
                bookedAt: b.bookedAt,
                method: AppLocalizations.of(context)!.mobile_trips_cardStripe,
            ),
        ];
    }

    // ── Flight ────────────────────────────────────────────────────────────────

    /// The airports this trip has yet to leave: once the traveller has flown out only the way home
    /// is left, and after that none.
    List<BookedDeparture> _stillToLeave(FlightTripBooking b) {
        final ways = <int, FlightSegment>{};
        for (final s in b.segments) {
            ways.putIfAbsent(s.itineraryIndex, () => s);
        }
        final firsts = [for (final i in ways.keys.toList()..sort()) ways[i]!];
        final now = DateTime.now();
        return [
            for (final (i, s) in firsts.indexed)
                BookedDeparture(
                    airport: s.origin,
                    destination: s.destination,
                    leavesAt: s.departure,
                    terminal: s.originTerminal,
                    home: firsts.length == 2 && i == 1,
                ),
        ].where((d) => isStillAhead(d, now)).toList();
    }

    List<Widget> _flight(BuildContext context, FlightTripBooking b) => [
        if (b.segments.isNotEmpty)
            _Panel(
                title: t.trips_sections_itinerary,
                icon: Icons.flight_takeoff_rounded,
                children: [
                    for (final leg in b.segments) _Leg(segment: leg, t: t),
                ],
            ),
        if (!_isCancelled(b.status))
            BookedLounges(
                departures: _stillToLeave(b),
                frame: (_, title, body) => _Panel(title: title, icon: Icons.weekend_outlined, children: [body]),
            ),
        if (b.passengers.isNotEmpty)
            _Panel(
                key: _passengersKey,
                title: t.trips_sections_passengers,
                icon: Icons.person_outline_rounded,
                children: [
                    for (final p in b.passengers)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Row(
                                        children: [
                                            Flexible(
                                                child: Text(
                                                    p.name,
                                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                                ),
                                            ),
                                            const SizedBox(width: 6),
                                            // The airline's own word for who this is.
                                            Text(
                                                '(${p.type})',
                                                style: TextStyle(fontSize: 12, color: context.colors.textMuted),
                                            ),
                                        ],
                                    ),
                                    // Green, because a ticket number is the thing that means
                                    // the airline has actually issued — see `isTicketed`.
                                    if (p.ticketNumber != null)
                                        Text(
                                            'E-Ticket: ${p.ticketNumber}',
                                            style: const TextStyle(fontSize: 12, color: Color(0xFF15803D)),
                                        ),
                                    // Usually assigned at check-in, so absent more often than
                                    // not. Shown only when the airline has given one, rather
                                    // than an empty row implying none was asked for.
                                    if (p.seatNumber != null && p.seatNumber!.isNotEmpty)
                                        Text(
                                            AppLocalizations.of(context)!.mobile_trips_seatNumber(p.seatNumber!),
                                            style: TextStyle(fontSize: 12, color: context.colors.textMuted),
                                        ),
                                ],
                            ),
                        ),
                ],
            ),
        _PaymentPanel(
            t: t,
            total: formatMoney(b.totalPaid, b.currency),
            bookedAt: b.bookedAt,
            provider: b.provider,
        ),
    ];

    // ── Golf ──────────────────────────────────────────────────────────────────

    List<Widget> _golf(BuildContext context, GolfTeeTimeBooking b) => [
        _Panel(
            title: t.trips_sections_stayDetails,
            icon: Icons.golf_course_rounded,
            rows: [
                _Row(AppLocalizations.of(context)!.golf_booking_date, _long(b.startsAt)),
                _Row(t.trips_golfCard_teeTime, formatTeeTime(
                    '${b.startsAt.hour.toString().padLeft(2, '0')}:'
                    '${b.startsAt.minute.toString().padLeft(2, '0')}',
                )),
                _Row(AppLocalizations.of(context)!.golf_booking_players, '${b.players}'),
                _Row(t.trips_labels_name, b.leadName),
                _Row(t.trips_labels_email, b.contactEmail),
            ],
        ),
        _Panel(
            title: t.trips_sections_payment,
            icon: Icons.credit_card_rounded,
            rows: [
                _Row(AppLocalizations.of(context)!.golf_booking_greenFee, formatMoney(b.greenFee, b.currency)),
                if (b.serviceFee > 0) _Row(AppLocalizations.of(context)!.checkout_serviceFee, formatMoney(b.serviceFee, b.currency)),
                // A refunded booking says so here rather than only in the badge.
                if (b.refundAmount > 0)
                    _Row(t.trips_golfCard_refunded(formatMoney(b.refundAmount, b.currency)), ''),
                _Row(
                    b.wasCharged ? t.trips_golfCard_totalPaid : t.trips_golfCard_notCharged,
                    formatMoney(b.totalPaid, b.currency),
                    strong: true,
                ),
            ],
        ),
    ];

    static String _long(DateTime d) => '${formatShortDate(d)}, ${d.year}';

    static bool _isCancelled(String status) => status.startsWith('cancel') || status == 'refunded';
}

// ─── Panels ───────────────────────────────────────────────────────────────────

/// "Booking status →", to `/booking/[reference]`.
class _StatusLink extends StatelessWidget {
    const _StatusLink({required this.reference});

    final String reference;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final link = Theme.of(context).brightness == Brightness.dark ? TwPalette.blue400 : TwPalette.blue600;
        return Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => context.push('/booking/${Uri.encodeComponent(reference)}'),
                child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                            Text(
                                t.mobile_trips_bookingStatus,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: link),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.chevron_right_rounded, size: 18, color: link),
                        ],
                    ),
                ),
            ),
        );
    }
}

class _Row {
    const _Row(this.label, this.value, {this.strong = false});
    final String label;
    final String value;
    final bool strong;
}

class _Panel extends StatelessWidget {
    const _Panel({
        required this.title,
        required this.icon,
        this.rows = const [],
        this.children = const [],
        super.key,
    });

    final String title;
    final IconData icon;
    final List<_Row> rows;
    final List<Widget> children;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: c.surface,
                border: Border.all(color: c.border),
                borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                        children: [
                            Icon(icon, size: 16, color: c.textMuted),
                            const SizedBox(width: 8),
                            Text(
                                title,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                ),
                            ),
                        ],
                    ),
                    const SizedBox(height: 10),
                    for (final row in rows)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Expanded(
                                        child: Text(
                                            row.label,
                                            style: TextStyle(fontSize: 13, color: c.textMuted),
                                        ),
                                    ),
                                    const SizedBox(width: 12),
                                    Flexible(
                                        child: Text(
                                            row.value,
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: row.strong ? FontWeight.w800 : FontWeight.w600,
                                                color: c.textPrimary,
                                            ),
                                        ),
                                    ),
                                ],
                            ),
                        ),
                    ...children,
                ],
            ),
        );
    }
}


/// The policy as it was agreed — shown, never acted on. #42 has no Cancel button.
class _CancellationPanel extends StatelessWidget {
    const _CancellationPanel({required this.booking, required this.t});

    final HotelStayBooking booking;
    final AppLocalizations t;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        final refundable = booking.refundable;
        final infos = booking.cancellationPolicy?['cancelPolicyInfos'];

        return _Panel(
            title: t.trips_sections_cancellationPolicy,
            icon: Icons.shield_outlined,
            children: [
                Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: refundable ? const Color(0x1A10B981) : const Color(0x1AEF4444),
                        borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                        children: [
                            Icon(
                                refundable ? Icons.check_circle_outline : Icons.cancel_outlined,
                                size: 16,
                                color: refundable ? const Color(0xFF059669) : const Color(0xFFEF4444),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(
                                    refundable
                                        ? t.trips_labels_freeCancellation
                                        : t.trips_labels_nonRefundable,
                                    style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: refundable
                                            ? const Color(0xFF047857)
                                            : const Color(0xFFDC2626),
                                    ),
                                ),
                            ),
                        ],
                    ),
                ),
                if (infos is List)
                    for (final info in infos)
                        if (info is Map)
                            Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                    t.trips_labels_afterDatePenalty(
                                        _when(info['cancelTime']),
                                        formatMoney(
                                            num.tryParse('${info['amount']}') ?? 0,
                                            '${info['currency'] ?? booking.currency}',
                                        ),
                                    ),
                                    style: TextStyle(fontSize: 13, color: c.textMuted),
                                ),
                            ),
                if (infos is! List || infos.isEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                            t.trips_labels_policyNotAvailable,
                            style: TextStyle(fontSize: 13, color: c.textMuted),
                        ),
                    ),
            ],
        );
    }

    static String _when(Object? raw) {
        final at = DateTime.tryParse('$raw');
        return at == null ? '$raw' : '${formatShortDate(at)}, ${at.year}';
    }
}

/// Special requests. api-v2 keeps these against the booking and does **not** send them on, so
/// the note under the field says exactly that rather than implying the hotel has agreed.
class _SpecialRequestsPanel extends StatefulWidget {
    const _SpecialRequestsPanel({required this.booking, required this.t, required this.onSaved});

    final HotelStayBooking booking;
    final AppLocalizations t;
    final VoidCallback onSaved;

    @override
    State<_SpecialRequestsPanel> createState() => _SpecialRequestsPanelState();
}

class _SpecialRequestsPanelState extends State<_SpecialRequestsPanel> {
    late final _text = TextEditingController(text: widget.booking.specialRequests ?? '');
    bool _busy = false;
    String? _error;

    @override
    void dispose() {
        _text.dispose();
        super.dispose();
    }

    Future<void> _save() async {
        setState(() {
            _busy = true;
            _error = null;
        });
        try {
            await bookingActions.saveRequests(widget.booking, _text.text);
            if (!mounted) return;
            setState(() => _busy = false);
            widget.onSaved();
        } catch (error) {
            if (!mounted) return;
            final t = AppLocalizations.of(context)!;
            setState(() {
                _busy = false;
                // With the translations: without them `errorMessage` answers in English,
                // which is how "Session expired" reached a Korean screen. See #75.
                _error = errorMessage(error, t: t);
            });
        }
    }

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        return _Panel(
            title: widget.t.trips_labels_specialRequests,
            icon: Icons.chat_bubble_outline_rounded,
            children: [
                TextField(
                    controller: _text,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                        hintText: AppLocalizations.of(context)!.trips_requestsForm_placeholder,
                        hintStyle: TextStyle(fontSize: 14, color: c.textSubtle),
                        filled: true,
                        fillColor: c.surfaceMuted,
                        contentPadding: const EdgeInsets.all(12),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                        ),
                    ),
                ),
                const SizedBox(height: 8),
                Text(
                    AppLocalizations.of(context)!.documents_voucher_requestsNotGuaranteed,
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                ),
                if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
                ],
                const SizedBox(height: 10),
                // The brand gradient, as V2's panel buttons carry it — a flat theme blue is
                // not the same control.
                Align(
                    alignment: Alignment.centerLeft,
                    child: AppGradientButton(
                        label: AppLocalizations.of(context)!.trips_requestsForm_submit,
                        compact: true,
                        isLoading: _busy,
                        onPressed: _busy ? null : _save,
                    ),
                ),
            ],
        );
    }
}

class _SharePanel extends StatefulWidget {
    const _SharePanel({required this.booking, required this.t});

    final HotelStayBooking booking;
    final AppLocalizations t;

    @override
    State<_SharePanel> createState() => _SharePanelState();
}

class _SharePanelState extends State<_SharePanel> {
    late final _email = TextEditingController(text: widget.booking.holderEmail);
    bool _busy = false;
    String? _message;
    bool _failed = false;

    @override
    void dispose() {
        _email.dispose();
        super.dispose();
    }

    Future<void> _send() async {
        setState(() {
            _busy = true;
            _message = null;
        });
        try {
            await bookingActions.share(widget.booking, _email.text);
            if (!mounted) return;
            setState(() {
                _busy = false;
                _failed = false;
                _message = widget.t.trips_shareForm_sentTo(_email.text.trim());
            });
        } catch (_) {
            if (!mounted) return;
            setState(() {
                _busy = false;
                _failed = true;
                _message = widget.t.trips_shareForm_sendError;
            });
        }
    }

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        return _Panel(
            title: widget.t.trips_shareForm_title,
            icon: Icons.mail_outline_rounded,
            children: [
                Text(
                    widget.t.trips_shareForm_blurb,
                    style: TextStyle(fontSize: 12.5, color: c.textMuted),
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                        hintText: widget.t.trips_shareForm_sendTo,
                        hintStyle: TextStyle(fontSize: 14, color: c.textSubtle),
                        filled: true,
                        fillColor: c.surfaceMuted,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                        ),
                    ),
                ),
                if (_message != null) ...[
                    const SizedBox(height: 8),
                    Text(
                        _message!,
                        style: TextStyle(
                            fontSize: 12,
                            color: _failed ? const Color(0xFFDC2626) : const Color(0xFF059669),
                        ),
                    ),
                ],
                const SizedBox(height: 10),
                Align(
                    alignment: Alignment.centerLeft,
                    child: AppGradientButton(
                        label: widget.t.trips_shareForm_submit,
                        compact: true,
                        isLoading: _busy,
                        onPressed: _busy ? null : _send,
                    ),
                ),
            ],
        );
    }
}

class _PaymentPanel extends StatelessWidget {
    const _PaymentPanel({
        required this.t,
        required this.total,
        required this.bookedAt,
        this.method,
        this.provider,
    });

    final AppLocalizations t;
    final String total;
    final DateTime? bookedAt;
    final String? method;
    final String? provider;

    @override
    Widget build(BuildContext context) => _Panel(
        title: t.trips_sections_payment,
        icon: Icons.credit_card_rounded,
        rows: [
            _Row(t.trips_labels_totalPaid, total, strong: true),
            if (method != null) _Row(t.trips_labels_paymentMethod, method!),
            if (provider != null && provider!.isNotEmpty) _Row(t.trips_labels_provider, provider!),
            if (bookedAt != null)
                _Row(t.trips_labels_bookedOn, '${formatShortDate(bookedAt!)}, ${bookedAt!.year}'),
        ],
    );
}

/// **Travel documents** — only the ones this booking has earned, each opening its own
/// screen (`/trips/document/:id`), as V2's `DocumentLinks` panel does.
///
/// A button offered too early promises something that does not exist, so when nothing is
/// available yet the reason is given instead: silence reads as a fault. Golf has its own
/// confirmation and no documents here, as on V2.
class _DocumentsPanel extends StatelessWidget {
    const _DocumentsPanel({required this.booking, required this.t});

    final TripBooking booking;
    final AppLocalizations t;

    @override
    Widget build(BuildContext context) {
        if (booking is GolfTeeTimeBooking) return const SizedBox.shrink();
        if (availableDocuments(booking).isEmpty && pendingReason(booking) == null) {
            return const SizedBox.shrink();
        }
        return _Panel(
            title: t.documents_section,
            icon: Icons.receipt_long_rounded,
            children: [DocumentLinkButtons(booking: booking)],
        );
    }
}

/// One flight, as V2's itinerary draws it: the two ends side by side, each with its own
/// time, airport, and the facts a traveller actually needs at the airport — the full date,
/// the terminal, and the cabin with the flight number.
class _Leg extends StatelessWidget {
    const _Leg({required this.segment, required this.t});

    final FlightSegment segment;
    final AppLocalizations t;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        // A flight that lands on a later day says so, or a 12:24 AM arrival reads as the
        // same evening.
        final days = DateTime(segment.arrival.year, segment.arrival.month, segment.arrival.day)
            .difference(DateTime(
                segment.departure.year,
                segment.departure.month,
                segment.departure.day,
            ))
            .inDays;

        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Expanded(
                        child: _End(
                            time: _clock(segment.departure),
                            dayOffset: 0,
                            code: segment.origin,
                            label: t.flights_itinerary_departFrom,
                            at: segment.departure,
                            terminal: segment.originTerminal,
                            segment: segment,
                            alignEnd: false,
                            t: t,
                        ),
                    ),
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Container(width: 28, height: 1, color: c.border),
                    ),
                    Expanded(
                        child: _End(
                            time: _clock(segment.arrival),
                            dayOffset: days,
                            code: segment.destination,
                            label: t.flights_itinerary_arriveAt,
                            at: segment.arrival,
                            terminal: segment.destinationTerminal,
                            segment: segment,
                            alignEnd: true,
                            t: t,
                        ),
                    ),
                ],
            ),
        );
    }

    static String _clock(DateTime d) {
        final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
        return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
    }
}

/// One end of a leg: the time, the airport, which end it is, and the facts under it.
class _End extends StatelessWidget {
    const _End({
        required this.time,
        required this.dayOffset,
        required this.code,
        required this.label,
        required this.at,
        required this.terminal,
        required this.segment,
        required this.alignEnd,
        required this.t,
    });

    final String time;
    final int dayOffset;
    final String code;
    final String label;
    final DateTime at;
    final String? terminal;
    final FlightSegment segment;
    final bool alignEnd;
    final AppLocalizations t;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        final align = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
        final textAlign = alignEnd ? TextAlign.right : TextAlign.left;

        final facts = <Widget>[
            // The full date, so a boarding pass can be checked against it.
            _Fact('${formatDayDate(at)}, ${at.year}, ${_Leg._clock(at)}', textAlign, c),
            // Italic when the airline has not named one: "we do not know yet" has to read
            // differently from a confirmed terminal.
            terminal == null || terminal!.isEmpty
                ? _Fact(t.flights_itinerary_terminalUnavailable, textAlign, c, italic: true)
                : _Fact(t.flights_itinerary_terminal(terminal!), textAlign, c),
            _Fact(
                '${_cabin(segment.cabinClass)} ${segment.airline}${segment.flightNumber}'.trim(),
                textAlign,
                c,
            ),
        ];

        return Column(
            crossAxisAlignment: align,
            children: [
                Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        // Flexible, so a narrow phone or a large text setting wraps the time
                        // rather than pushing it off the panel.
                        Flexible(
                            child: Text(
                                time,
                                style: TextStyle(
                                    fontSize: 20,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                ),
                            ),
                        ),
                        if (dayOffset > 0)
                            Text(
                                '+$dayOffset',
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(fontSize: 11, color: c.textMuted),
                            ),
                    ],
                ),
                const SizedBox(height: 4),
                Text(code, style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
                const SizedBox(height: 10),
                Text(
                    label.toUpperCase(),
                    style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w600,
                        color: c.textMuted,
                    ),
                ),
                const SizedBox(height: 4),
                ...facts,
            ],
        );
    }

    /// `economy` is how the column stores it; a traveller reads "Economy".
    static String _cabin(String raw) {
        if (raw.isEmpty) return '';
        final spaced = raw.replaceAll('_', ' ');
        return spaced[0].toUpperCase() + spaced.substring(1);
    }
}

class _Fact extends StatelessWidget {
    const _Fact(this.text, this.align, this.colors, {this.italic = false});

    final String text;
    final TextAlign align;
    final AppColors colors;
    final bool italic;

    @override
    Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(
            text,
            textAlign: align,
            style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: colors.textMuted,
                fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            ),
        ),
    );
}
