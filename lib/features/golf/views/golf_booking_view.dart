import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_kit.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_trip_extras.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/app_buttons.dart';
import 'package:cheapest_go_mobile/shared/components/skeleton.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/lib/document_pdf.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';

/// `/golf/bookings/:reference`: the customer's own booking. V2's `golf-booking-view.tsx`.
///
/// Asking for it also brings it up to date with the payment. While it still waits on the card this
/// keeps asking for a minute, so it moves on by itself after paying.
class GolfBookingView extends StatefulWidget {
    const GolfBookingView({required this.reference, required this.onAskTeam, super.key});

    final String reference;
    final AskTeam onAskTeam;

    @override
    State<GolfBookingView> createState() => _GolfBookingViewState();
}

class _GolfBookingViewState extends State<GolfBookingView> {
    static const _every = Duration(seconds: 4);
    static const _times = 15;

    GolfRound? _booking;
    bool _loading = true;
    bool _missing = false;
    Timer? _poll;
    int _polls = 0;

    bool _asking = false;
    bool _cancelling = false;
    String? _cancelError;
    bool _downloading = false;
    bool _receiptFailed = false;

    @override
    void initState() {
        super.initState();
        unawaited(_load());
    }

    @override
    void dispose() {
        _poll?.cancel();
        super.dispose();
    }

    Future<void> _load() async {
        if (_booking == null) setState(() => _loading = true);
        GolfRound? booking;
        var missing = false;
        try {
            booking = await golfApi.booking(widget.reference);
        } on ApiError catch (e) {
            missing = e.status == 404;
        } catch (_) {
            // Said on the page, unless there is a booking on it already.
        }
        if (!mounted) return;
        setState(() {
            _loading = false;
            _missing = missing;
            _booking = booking ?? _booking;
        });
        if (_booking?.status == 'held' && _polls < _times) {
            _polls++;
            _poll = Timer(_every, () => unawaited(_load()));
        }
    }

    Future<void> _cancel() async {
        final t = AppLocalizations.of(context)!;
        setState(() {
            _cancelling = true;
            _cancelError = null;
        });
        try {
            final after = await golfApi.cancel(widget.reference);
            if (mounted) setState(() => _booking = after);
        } on ApiError catch (e) {
            if (!mounted) return;
            // It moved on while the page was open: read it again rather than complain.
            if (const {'FREE_CANCELLATION_ENDED', 'BOOKING_CHANGED', 'NOT_CANCELLABLE'}.contains(e.code)) {
                _asking = false;
                await _load();
            } else {
                setState(() => _cancelError = t.golf_booking_cancelFailed);
            }
        } catch (_) {
            if (mounted) setState(() => _cancelError = t.golf_booking_cancelFailed);
        } finally {
            if (mounted) setState(() => _cancelling = false);
        }
    }

    Future<void> _receipt() async {
        setState(() {
            _downloading = true;
            _receiptFailed = false;
        });
        try {
            final pdf = await golfApi.receipt(widget.reference);
            await savePdf(Uint8List.fromList(pdf), filename: 'Receipt-${widget.reference}.pdf');
        } catch (_) {
            if (mounted) setState(() => _receiptFailed = true);
        } finally {
            if (mounted) setState(() => _downloading = false);
        }
    }

    /// Written with no length, as V2's calendar file has none: how long the round takes is not known.
    Future<void> _calendar(GolfRound b) {
        String stamp(DateTime d) =>
            '${d.toUtc().toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
        return launchUrl(
            Uri.https('calendar.google.com', '/calendar/render', {
                'action': 'TEMPLATE',
                'text': b.course.name,
                'dates': '${stamp(b.startsAt)}/${stamp(b.startsAt)}',
                'details': b.reference,
                'location': [b.course.name, b.course.address ?? '', b.course.city, b.course.country]
                    .where((s) => s.isNotEmpty).join(', '),
            }),
            mode: LaunchMode.externalApplication,
        );
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final b = _booking;
        return Scaffold(
            body: SafeArea(
                bottom: false,
                child: Column(
                    children: [
                        GolfBar(
                            title: t.golf_booking_yourBooking,
                            onBack: () => context.canPop() ? context.pop() : context.go('/trips'),
                        ),
                        Expanded(
                            child: RefreshIndicator(
                                onRefresh: _load,
                                child: ListView(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                                    children: b != null
                                        ? _page(t, b)
                                        : _loading
                                        ? const [
                                            Skeleton(height: 180, borderRadius: 16),
                                            SizedBox(height: 14),
                                            Skeleton(height: 320, borderRadius: 16),
                                        ]
                                        : _missing
                                        ? [
                                            GolfState(
                                                title: t.golf_booking_missingTitle,
                                                body: t.golf_booking_missingBody,
                                                action: (t.golf_seeAll, () => context.go('/golf')),
                                            ),
                                        ]
                                        : [GolfState.failed(context, _load)],
                                ),
                            ),
                        ),
                    ],
                ),
            ),
        );
    }

    /// A moment on the course's clock and named so, or on the phone's and named so.
    String _when(AppLocalizations t, DateTime? at, GolfRound b) {
        if (at == null) return '';
        final clock = roundClock(at, b.course.timezone);
        final text = '${clock.date} ${clock.time}';
        return clock.onCourseClock
            ? '$text (${t.golf_booking_courseTime(b.course.city)})'
            : t.golf_booking_yourTime(text);
    }

    List<Widget> _page(AppLocalizations t, GolfRound b) {
        final c = context.colors;
        final live = b.status == 'requested' || b.status == 'confirmed';
        final muted = TextStyle(fontSize: 13, height: 1.45, color: c.textMuted);
        final failed = Theme.of(context).colorScheme.error;
        final (icon, tone, title, body) = _status(t, b);
        final done = stepsDone(b, DateTime.now());

        Widget row(String label, String value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Expanded(child: Text(label, style: TextStyle(color: c.textMuted))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: SelectableText(
                            value,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontWeight: FontWeight.w500, color: c.textPrimary),
                        ),
                    ),
                ],
            ),
        );

        return [
            GolfPanel(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Icon(icon, size: 26, color: tone),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(
                                                title,
                                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.textPrimary),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(body, style: TextStyle(height: 1.45, color: c.textSecondary)),
                                        ],
                                    ),
                                ),
                            ],
                        ),
                        if (b.status == 'held') ...[
                            const SizedBox(height: 14),
                            AppGradientButton(
                                label: t.golf_booking_finishPaying,
                                onPressed: () => context.push(Uri(
                                    path: '/golf/${b.course.slug}/book',
                                    queryParameters: {
                                        'teeTime': b.teeTimeId,
                                        'players': '${b.players}',
                                        if (b.price.extras.isNotEmpty)
                                            'extras': formatExtras({for (final e in b.price.extras) e.code: e.quantity}),
                                    },
                                ).toString()),
                            ),
                        ] else if (!live) ...[
                            const SizedBox(height: 14),
                            AppSecondaryButton(
                                label: t.golf_booking_pickAnother,
                                onPressed: () => context.push('/golf/${b.course.slug}'),
                            ),
                        ],
                    ],
                ),
            ),
            if (done != null)
                GolfPanel(
                    title: t.golf_booking_timeline_title,
                    child: Column(
                        children: [
                            for (final (i, step) in [
                                t.golf_booking_timeline_authorised,
                                t.golf_booking_timeline_courseConfirms,
                                t.golf_booking_timeline_charged,
                                t.golf_booking_timeline_teeOff,
                            ].indexed)
                                Semantics(
                                    label: '$step, ${i < done ? t.golf_booking_timeline_state_done
                                        : i == done ? t.golf_booking_timeline_state_current
                                        : t.golf_booking_timeline_state_upcoming}',
                                    excludeSemantics: true,
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 5),
                                        child: Row(
                                            children: [
                                                Icon(
                                                    i < done
                                                        ? Icons.check_circle_rounded
                                                        : i == done
                                                        ? Icons.radio_button_checked_rounded
                                                        : Icons.radio_button_unchecked_rounded,
                                                    size: 20,
                                                    color: i < done ? _green : i == done ? c.accent : c.textMuted,
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                    step,
                                                    style: TextStyle(
                                                        fontWeight: i == done ? FontWeight.w700 : FontWeight.w400,
                                                        color: i > done ? c.textMuted : c.textPrimary,
                                                    ),
                                                ),
                                            ],
                                        ),
                                    ),
                                ),
                        ],
                    ),
                ),
            RoundSummary(course: b.course, startsAt: b.startsAt, players: b.players, price: b.price),
            GolfPanel(
                child: Column(
                    children: [
                        row(t.golf_booking_reference, b.reference),
                        row(t.golf_booking_leadName, b.leadName),
                        if (b.playerNames.isNotEmpty) row(t.golf_booking_otherPlayersLabel, b.playerNames.join(', ')),
                        row(t.golf_booking_email, b.contactEmail),
                        if (b.contactPhone != null) row(t.golf_booking_phoneLabel, b.contactPhone!),
                    ],
                ),
            ),
            if (live)
                GolfPanel(
                    title: t.golf_booking_where_title,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Text(b.course.name, style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary)),
                            Text(
                                [?b.course.address, '${b.course.city}, ${b.course.country}'].join(' · '),
                                style: TextStyle(height: 1.4, color: c.textSecondary),
                            ),
                            TextButton(
                                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                onPressed: () => launchUrl(
                                    courseMapUri(b.course.name, b.course.address, b.course.city, b.course.country),
                                    mode: LaunchMode.externalApplication,
                                ),
                                child: Text(t.golf_booking_where_openMap),
                            ),
                        ],
                    ),
                ),
            GolfPanel(
                title: t.golf_booking_documents_title,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        if (b.receipt != null) ...[
                            AppSecondaryButton(
                                label: _downloading
                                    ? t.golf_booking_documents_receiptLoading
                                    : b.receipt == 'refunded'
                                    ? t.golf_booking_documents_receiptRefunded
                                    : t.golf_booking_documents_receipt,
                                onPressed: _downloading ? null : _receipt,
                            ),
                            const SizedBox(height: 10),
                        ],
                        if (_receiptFailed) ...[
                            Text(t.golf_booking_documents_receiptError, style: TextStyle(color: failed)),
                            const SizedBox(height: 10),
                        ],
                        if (b.receipt == null && (b.status == 'held' || b.status == 'requested')) ...[
                            Text(t.golf_booking_documents_receiptLater, style: muted),
                            const SizedBox(height: 10),
                        ],
                        if (b.status == 'confirmed') ...[
                            AppSecondaryButton(
                                label: t.golf_booking_documents_calendar,
                                onPressed: () => _calendar(b),
                            ),
                            const SizedBox(height: 10),
                        ],
                        AppSecondaryButton(
                            label: t.golf_booking_documents_help,
                            onPressed: () => widget.onAskTeam(t.golf_booking_supportAsk(b.reference)),
                        ),
                    ],
                ),
            ),
            if (live) ...[
                _cancellation(t, b, muted, failed),
                GolfTripExtras(
                    city: b.course.city,
                    country: b.course.country,
                    address: b.course.address,
                    date: roundDay(b.startsAt, b.course.timezone),
                    players: b.players,
                ),
            ],
        ];
    }

    static const _green = Color(0xFF16A34A);

    /// Declined and cancelled have two messages each, because whose doing it was is the news.
    (IconData, Color, String, String) _status(AppLocalizations t, GolfRound b) {
        final c = context.colors;
        final failed = Theme.of(context).colorScheme.error;
        return switch (b.status) {
            'held' => (
                Icons.credit_card_rounded, c.accent, t.golf_booking_status_held_title,
                t.golf_booking_status_held_body(_when(t, b.holdExpiresAt, b)),
            ),
            'requested' => (
                Icons.schedule_rounded, c.accent, t.golf_booking_status_requested_title,
                t.golf_booking_status_requested_body(_when(t, b.decideBy, b)),
            ),
            'confirmed' => (
                Icons.check_circle_outline_rounded, _green, t.golf_booking_status_confirmed_title,
                t.golf_booking_status_confirmed_body,
            ),
            'declined' when b.closeReason == 'not_confirmed_in_time' => (
                Icons.cancel_outlined, failed, t.golf_booking_status_notAnswered_title,
                t.golf_booking_status_notAnswered_body,
            ),
            'declined' => (
                Icons.cancel_outlined, failed, t.golf_booking_status_declined_title,
                t.golf_booking_status_declined_body,
            ),
            'cancelled' => (
                Icons.cancel_outlined,
                b.closeReason == 'cancelled_by_team' ? failed : c.textMuted,
                b.closeReason == 'cancelled_by_team'
                    ? t.golf_booking_status_cancelledByTeam_title
                    : t.golf_booking_status_cancelled_title,
                b.refundAmount > 0
                    ? t.golf_booking_refunded(golfMoney(b.refundAmount, b.price.currency))
                    : b.closeReason == 'cancelled_by_team'
                    ? t.golf_booking_status_cancelledByTeam_body
                    : t.golf_booking_status_cancelled_body,
            ),
            _ => (
                Icons.cancel_outlined, c.textMuted, t.golf_booking_status_expired_title,
                t.golf_booking_status_expired_body,
            ),
        };
    }

    /// The way out. It asks first and says what comes back. Whether it can be done is api-v2's to
    /// say; once free cancellation has ended the way out is a person.
    Widget _cancellation(AppLocalizations t, GolfRound b, TextStyle muted, Color failed) {
        final c = context.colors;
        final until = _when(t, b.freeCancelUntil, b);
        final request = b.status == 'requested';
        return GolfPanel(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    if (!b.cancellable) ...[
                        Text(t.golf_booking_freeCancelEnded(until), style: muted),
                        const SizedBox(height: 10),
                        AppSecondaryButton(
                            label: t.golf_booking_contactSupport,
                            onPressed: () => widget.onAskTeam(t.golf_booking_supportDraft(b.reference)),
                        ),
                    ] else ...[
                        if (!request) ...[
                            Text(t.golf_booking_freeCancelUntil(until), style: muted),
                            const SizedBox(height: 10),
                        ],
                        if (!_asking)
                            AppSecondaryButton(
                                label: request ? t.golf_booking_cancelRequest : t.golf_booking_cancelBooking,
                                onPressed: () => setState(() => _asking = true),
                            )
                        else ...[
                            Text(
                                request
                                    ? t.golf_booking_cancelRequestNote
                                    : t.golf_booking_refundNote(golfMoney(b.price.total, b.price.currency)),
                                style: TextStyle(height: 1.4, color: c.textPrimary),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: failed, foregroundColor: Colors.white),
                                onPressed: _cancelling ? null : _cancel,
                                child: Text(_cancelling ? t.golf_booking_cancelling : t.golf_booking_confirmCancel),
                            ),
                            TextButton(
                                onPressed: _cancelling
                                    ? null
                                    : () => setState(() {
                                        _asking = false;
                                        _cancelError = null;
                                    }),
                                child: Text(t.golf_booking_keepBooking),
                            ),
                        ],
                        if (_cancelError != null) Text(_cancelError!, style: TextStyle(color: failed)),
                    ],
                ],
            ),
        );
    }
}
