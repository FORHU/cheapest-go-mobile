import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/features/trips/api/booking_cancel.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// The cancel control at the foot of a booking, in the softest red the page has — V2's
/// `CancelPanel`.
class CancelBookingPanel extends StatelessWidget {
    const CancelBookingPanel({required this.label, required this.onPressed, this.note, super.key});

    final String label;
    final VoidCallback onPressed;
    final String? note;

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
                children: [
                    SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                            onPressed: onPressed,
                            icon: const Icon(Icons.cancel_outlined, size: 16),
                            label: Text(label),
                            style: TextButton.styleFrom(
                                foregroundColor: _red,
                                backgroundColor: _redSoft,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                        ),
                    ),
                    if (note != null) ...[
                        const SizedBox(height: 10),
                        Text(note!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.textMuted)),
                    ],
                ],
            ),
        );
    }
}

const _red = Color(0xFFDC2626);
const _redSoft = Color(0x14EF4444);

/// Opens the stay's cancellation sheet. Resolves to the result when something was cancelled.
Future<HotelCancelResult?> showHotelCancelSheet(
    BuildContext context, {
    required String reference,
    String? propertyName,
}) {
    return showModalBottomSheet<HotelCancelResult>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => HotelCancelSheet(reference: reference, propertyName: propertyName),
    );
}

/// Cancelling a stay, with the money said first — V2's `HotelCancelModal`.
///
/// Opening it cancels nothing. Confirming reads the figure again, and if what the traveller
/// would receive moved while it was open, nothing is cancelled and the new amount is shown.
class HotelCancelSheet extends StatefulWidget {
    const HotelCancelSheet({required this.reference, this.propertyName, super.key});

    final String reference;
    final String? propertyName;

    @override
    State<HotelCancelSheet> createState() => _HotelCancelSheetState();
}

enum _Stage { loading, ready, changed, working, done, loadError, cancelError }

class _HotelCancelSheetState extends State<HotelCancelSheet> {
    _Stage _stage = _Stage.loading;
    CancelPreview? _preview;
    HotelCancelResult? _result;

    /// The server's own words when the hotel refused or did not answer.
    String? _cancelError;

    @override
    void initState() {
        super.initState();
        _load();
    }

    Future<void> _load() async {
        setState(() => _stage = _Stage.loading);
        try {
            final preview = await bookingCancel.hotelPreview(widget.reference);
            if (!mounted) return;
            setState(() {
                _preview = preview;
                _stage = _Stage.ready;
            });
        } catch (_) {
            if (mounted) setState(() => _stage = _Stage.loadError);
        }
    }

    Future<void> _confirm() async {
        final preview = _preview;
        if (preview == null || _stage == _Stage.working) return;
        setState(() => _stage = _Stage.working);
        try {
            final outcome = await bookingCancel.confirmHotelCancellation(widget.reference, preview);
            if (!mounted) return;
            switch (outcome) {
                case HotelCancelChanged(:final preview):
                    setState(() {
                        _preview = preview;
                        _stage = _Stage.changed;
                    });
                case HotelCancelled(:final result):
                    setState(() {
                        _result = result;
                        _stage = _Stage.done;
                    });
            }
        } catch (error) {
            if (!mounted) return;
            // A refusal the hotel gave, or an answer it never gave, is explained by the server
            // in the terms that matter. Said in its words; otherwise the generic line.
            final code = error is ApiError ? error.code : null;
            setState(() {
                _cancelError = (code == 'CANCEL_REFUSED' || code == 'CANCEL_UNCONFIRMED') && error is ApiError
                    ? error.message
                    : null;
                _stage = _Stage.cancelError;
            });
        }
    }

    void _close() => Navigator.of(context).pop(_result);

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final preview = _preview;
        final busy = _stage == _Stage.working;

        return PopScope(
            canPop: !busy,
            onPopInvokedWithResult: (didPop, _) {},
            child: SafeArea(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            Text(t.trips_hotelCancel_title,
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.textPrimary)),
                            if (widget.propertyName != null && widget.propertyName!.isNotEmpty)
                                Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(widget.propertyName!, style: TextStyle(fontSize: 13, color: c.textMuted)),
                                ),
                            const SizedBox(height: 18),
                            ..._content(t, c, preview, busy),
                        ],
                    ),
                ),
            ),
        );
    }

    List<Widget> _content(AppLocalizations t, AppColors c, CancelPreview? preview, bool busy) {
        if (_stage == _Stage.loading) {
            return [
                Row(children: [
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t.trips_hotelCancel_loading, style: TextStyle(fontSize: 13, color: c.textMuted))),
                ]),
            ];
        }
        if (_stage == _Stage.loadError) {
            return [
                Text(t.trips_hotelCancel_loadError, style: const TextStyle(fontSize: 13, color: _red)),
                const SizedBox(height: 16),
                Row(children: [
                    FilledButton(onPressed: _load, child: Text(t.trips_loadFailed_retry)),
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: _close, child: Text(t.trips_hotelCancel_close)),
                ]),
            ];
        }
        if (_stage == _Stage.done && _result != null) {
            final result = _result!;
            return [
                Text(
                    result.refundFailed
                        ? t.trips_hotelCancel_doneRefundFailed
                        : result.refunded
                            ? t.trips_hotelCancel_doneRefunded
                            : t.trips_hotelCancel_doneNoRefund,
                    style: TextStyle(fontSize: 14, height: 1.45, color: c.textPrimary),
                ),
                const SizedBox(height: 18),
                FilledButton(onPressed: _close, child: Text(t.trips_hotelCancel_close)),
            ];
        }
        if (preview == null) return const [];

        final changed = _stage == _Stage.changed;
        if (!preview.cancellable) {
            return [
                if (changed) _ChangedNotice(t: t),
                Text(
                    preview.reason == 'already_cancelled' ? t.trips_hotelCancel_alreadyCancelled : t.trips_hotelCancel_notCancellable,
                    style: TextStyle(fontSize: 14, color: c.textPrimary),
                ),
                const SizedBox(height: 18),
                OutlinedButton(onPressed: _close, child: Text(t.trips_hotelCancel_close)),
            ];
        }

        final type = preview.refundType;
        final confirmLabel = type == 'no_refund'
            ? t.trips_hotelCancel_confirmNoRefund
            : t.trips_hotelCancel_confirmRefund(formatMoney(preview.refundAmount, preview.currency));
        final deadline = preview.deadline;

        return [
            if (changed) _ChangedNotice(t: t),
            if (preview.isRefundRetry) ...[
                Text(t.trips_hotelCancel_refundRetry, style: TextStyle(fontSize: 14, color: c.textPrimary)),
                const SizedBox(height: 12),
            ],
            _MoneyLine(label: t.trips_hotelCancel_paid, value: formatMoney(preview.paidAmount, preview.currency)),
            _MoneyLine(label: t.trips_hotelCancel_penalty, value: formatMoney(preview.penaltyAmount, preview.currency)),
            Divider(height: 16, color: c.border),
            _MoneyLine(label: t.trips_hotelCancel_refund, value: formatMoney(preview.refundAmount, preview.currency), strong: true),
            const SizedBox(height: 12),
            Text(
                type == 'full_refund'
                    ? t.trips_hotelCancel_fullRefund
                    : type == 'partial_refund'
                        ? t.trips_hotelCancel_partialRefund
                        : t.trips_hotelCancel_noRefund,
                style: TextStyle(fontSize: 14, color: c.textPrimary),
            ),
            if (deadline != null)
                Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                        type == 'full_refund'
                            ? t.trips_hotelCancel_freeUntil(_longDate(deadline))
                            : t.trips_hotelCancel_feeRisesOn(_longDate(deadline)),
                        style: TextStyle(fontSize: 12, color: c.textMuted),
                    ),
                ),
            if (_stage == _Stage.cancelError)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_cancelError ?? t.trips_hotelCancel_failed, style: const TextStyle(fontSize: 13, color: _red)),
                ),
            const SizedBox(height: 20),
            FilledButton(
                onPressed: busy ? null : _confirm,
                style: FilledButton.styleFrom(backgroundColor: _red, padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(busy ? t.trips_hotelCancel_working : confirmLabel),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: busy ? null : _close,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(t.trips_hotelCancel_keep),
            ),
        ];
    }
}

/// Opens the flight's cancellation sheet. Resolves to true when the booking changed.
Future<bool?> showFlightCancelSheet(
    BuildContext context, {
    required String bookingId,
    required num originalAmount,
    required String currency,
}) {
    return showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => FlightCancelSheet(bookingId: bookingId, originalAmount: originalAmount, currency: currency),
    );
}

/// Cancelling a flight — V2's `CancellationModal`: the airline's quote first, then a second
/// step that says it cannot be undone.
class FlightCancelSheet extends StatefulWidget {
    const FlightCancelSheet({required this.bookingId, required this.originalAmount, required this.currency, super.key});

    final String bookingId;
    final num originalAmount;
    final String currency;

    @override
    State<FlightCancelSheet> createState() => _FlightCancelSheetState();
}

class _FlightCancelSheetState extends State<FlightCancelSheet> {
    int _step = 1;
    bool _loading = true;
    FlightCancelQuote? _quote;

    /// Said instead of the quote: the flight is cancelled already, or cannot be cancelled here.
    String? _notice;
    String? _error;

    /// Something changed on the server, so the page behind should read the booking again.
    bool _changed = false;

    @override
    void initState() {
        super.initState();
        _fetchQuote();
    }

    Future<void> _fetchQuote() async {
        try {
            final quote = await bookingCancel.flightQuote(widget.bookingId);
            if (!mounted) return;
            final l = AppLocalizations.of(context)!;
            setState(() {
                _loading = false;
                if (quote.alreadyCancelled) {
                    _notice = l.trips_hotelCancel_alreadyCancelled;
                    _changed = true;
                } else if (quote.ok) {
                    _quote = quote;
                } else if (quote.manualOnly) {
                    _error = l.mobile_trips_flightCancel_manual;
                } else {
                    _error = quote.error ?? l.trips_hotelCancel_loadError;
                }
            });
        } catch (error) {
            if (!mounted) return;
            setState(() {
                _loading = false;
                _error = error is ApiError ? error.message : AppLocalizations.of(context)!.trips_hotelCancel_loadError;
            });
        }
    }

    Future<void> _confirm() async {
        final t = AppLocalizations.of(context)!;
        final messenger = ScaffoldMessenger.maybeOf(context);
        setState(() {
            _loading = true;
            _error = null;
        });
        try {
            final outcome = await bookingCancel.cancelFlight(widget.bookingId, cancellationId: _quote?.cancellationId);
            if (!mounted) return;
            _changed = true;
            switch (outcome) {
                case FlightCancelOutcome.refused:
                case FlightCancelOutcome.manualOnly:
                    setState(() {
                        _loading = false;
                        _error = outcome == FlightCancelOutcome.manualOnly
                            ? t.mobile_trips_flightCancel_manual
                            : t.mobile_trips_flightCancel_refused;
                    });
                    return;
                case FlightCancelOutcome.refundFailed:
                    messenger?.showSnackBar(SnackBar(content: Text(t.mobile_trips_flightCancel_refundFailed)));
                case FlightCancelOutcome.refundPending:
                    messenger?.showSnackBar(SnackBar(content: Text(t.trips_flightBookingCard_successBanners_refundProcessing)));
                case FlightCancelOutcome.refunded:
                    messenger?.showSnackBar(SnackBar(content: Text(t.trips_flightBookingCard_successBanners_refundProcessed)));
                case FlightCancelOutcome.cancelled:
                    messenger?.showSnackBar(SnackBar(content: Text(t.trips_flightBookingCard_successBanners_cancelled)));
            }
            Navigator.of(context).pop(true);
        } catch (error) {
            if (!mounted) return;
            setState(() {
                _loading = false;
                _error = error is ApiError ? error.message : t.trips_hotelCancel_failed;
            });
        }
    }

    void _close() => Navigator.of(context).pop(_changed);

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final quote = _quote;
        final currency = quote?.currency ?? widget.currency;

        return SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        Text(
                            _step == 1 ? t.trips_cancellationModal_cancelBooking : t.trips_cancellationModal_confirm,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                        const SizedBox(height: 16),
                        if (_loading)
                            Row(children: [
                                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                                const SizedBox(width: 10),
                                Text(
                                    _step == 1 ? t.trips_cancellationModal_loadingPolicy : t.trips_cancellationModal_cancelling,
                                    style: TextStyle(fontSize: 13, color: c.textMuted),
                                ),
                            ])
                        else if (_notice != null) ...[
                            Text(_notice!, style: TextStyle(fontSize: 14, color: c.textPrimary)),
                            const SizedBox(height: 18),
                            OutlinedButton(onPressed: _close, child: Text(t.trips_cancellationModal_close)),
                        ] else if (_error != null) ...[
                            Text(_error!, style: const TextStyle(fontSize: 14, color: _red)),
                            const SizedBox(height: 18),
                            OutlinedButton(onPressed: _close, child: Text(t.trips_cancellationModal_close)),
                        ] else if (_step == 1 && quote != null) ...[
                            Text(t.mobile_trips_flightCancel_review, style: TextStyle(fontSize: 13, color: c.textMuted)),
                            const SizedBox(height: 14),
                            Text(t.trips_cancellationFeeCard_ifYouCancelNow,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                            const SizedBox(height: 8),
                            _MoneyLine(label: t.trips_refund_paid, value: formatMoney(widget.originalAmount, currency)),
                            _MoneyLine(label: t.trips_cancellationFeeCard_fee, value: formatMoney(quote.penaltyAmount, currency)),
                            Divider(height: 16, color: c.border),
                            _MoneyLine(
                                label: t.trips_cancellationFeeCard_youllReceive,
                                value: formatMoney(quote.refundAmount, currency),
                                strong: true,
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                                onPressed: () => setState(() => _step = 2),
                                style: FilledButton.styleFrom(backgroundColor: _red, padding: const EdgeInsets.symmetric(vertical: 14)),
                                child: Text(t.checkout_continue),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                                onPressed: _close,
                                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                child: Text(t.trips_cancellationModal_keepBooking),
                            ),
                        ] else if (_step == 2) ...[
                            Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: _redSoft, borderRadius: BorderRadius.circular(12)),
                                child: Text(
                                    '${t.trips_cancellationModal_important} ${t.mobile_trips_flightCancel_cannotUndo}',
                                    style: const TextStyle(fontSize: 13, height: 1.45, color: _red),
                                ),
                            ),
                            const SizedBox(height: 14),
                            Text(t.trips_cancellationModal_confirmQuestion,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary)),
                            const SizedBox(height: 20),
                            FilledButton(
                                onPressed: _confirm,
                                style: FilledButton.styleFrom(backgroundColor: _red, padding: const EdgeInsets.symmetric(vertical: 14)),
                                child: Text(t.trips_cancellationModal_confirm),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                                onPressed: () => setState(() => _step = 1),
                                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                                child: Text(t.checkout_back),
                            ),
                        ],
                    ],
                ),
            ),
        );
    }
}

class _ChangedNotice extends StatelessWidget {
    const _ChangedNotice({required this.t});

    final AppLocalizations t;

    @override
    Widget build(BuildContext context) {
        return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0x1AF59E0B),
                border: Border.all(color: const Color(0x66F59E0B)),
                borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text(t.trips_hotelCancel_changedTitle,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
                    const SizedBox(height: 4),
                    Text(t.trips_hotelCancel_changedBody, style: const TextStyle(fontSize: 13, color: Color(0xFF92400E))),
                ],
            ),
        );
    }
}

class _MoneyLine extends StatelessWidget {
    const _MoneyLine({required this.label, required this.value, this.strong = false});

    final String label;
    final String value;
    final bool strong;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
                children: [
                    Expanded(
                        child: Text(label,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                                color: strong ? c.textPrimary : c.textMuted,
                            )),
                    ),
                    Text(value,
                        style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w800 : FontWeight.w600, color: c.textPrimary)),
                ],
            ),
        );
    }
}

String _longDate(DateTime d) => '${formatShortDate(d)}, ${d.year}';
