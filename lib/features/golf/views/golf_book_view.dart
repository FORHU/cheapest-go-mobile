import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_kit.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/app_buttons.dart';
import 'package:cheapest_go_mobile/shared/components/skeleton.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/lib/dial_codes.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/payments/payment_gateway.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';

/// `/golf/:slug/book`: the checkout for a tee time. V2's `golf-book-view.tsx`.
///
/// Extras, who is playing, then the card. Starting takes the spots for 15 minutes; paying
/// authorises the card, which makes it a request for the team to confirm with the course, and
/// nothing is charged until they do. The figures are api-v2's throughout.
class GolfBookView extends StatefulWidget {
    const GolfBookView({
        required this.slug,
        required this.teeTimeId,
        required this.players,
        required this.signedIn,
        required this.onSignIn,
        this.date,
        this.extras = const {},
        this.leadName = '',
        this.email,
        super.key,
    });

    final String slug;
    final String teeTimeId;
    final int players;
    final bool signedIn;
    final VoidCallback onSignIn;
    final String? date;

    /// By code, how many of each.
    final Map<String, int> extras;

    /// The traveller's own, to start with: most people book for themselves.
    final String leadName;

    /// Null for an account without one, and then the confirmation's address is asked for.
    final String? email;

    @override
    State<GolfBookView> createState() => _GolfBookViewState();
}

class _GolfBookViewState extends State<GolfBookView> {
    late final _extras = {
        for (final e in widget.extras.entries) e.key: e.value.clamp(0, widget.players),
    };
    late final _name = TextEditingController(text: widget.leadName);
    final _phone = TextEditingController();
    final _email = TextEditingController();
    late final _others = [for (var i = 1; i < widget.players; i++) TextEditingController()];
    String _dialCode = brandDialCode;

    TeeQuote? _quote;
    bool _loading = true;
    bool _repricing = false;

    /// The tee time cannot be booked: taken, closed, too soon, or too few spots for this party.
    bool _gone = false;
    int? _spotsLeft;
    int _run = 0;

    /// What was typed wrong, by field.
    Map<String, String> _wrong = const {};
    String? _notice;
    String? _error;
    bool _busy = false;

    HeldRound? _held;
    Timer? _tick;

    bool get _needsEmail => widget.signedIn && (widget.email ?? '').isEmpty;

    @override
    void initState() {
        super.initState();
        unawaited(_load());
    }

    @override
    void didUpdateWidget(GolfBookView oldWidget) {
        super.didUpdateWidget(oldWidget);
        // Signed in from here: their own name, if none was typed meanwhile.
        if (_name.text.isEmpty && widget.leadName.isNotEmpty) _name.text = widget.leadName;
    }

    @override
    void dispose() {
        _tick?.cancel();
        for (final f in [_name, _phone, _email, ..._others]) {
            f.dispose();
        }
        super.dispose();
    }

    Future<void> _load() async {
        final run = ++_run;
        setState(() {
            _loading = _quote == null;
            _repricing = true;
        });
        TeeQuote? quote;
        var gone = false;
        int? spots;
        try {
            quote = await golfApi.quote(
                widget.teeTimeId,
                players: widget.players,
                extras: {for (final e in _extras.entries) if (e.value > 0) e.key: e.value},
            );
        } on ApiError catch (e) {
            gone = e.status == 409 || e.status == 404;
            spots = (e.body?['spotsLeft'] as num?)?.toInt();
        } catch (_) {
            // Said on the page.
        }
        if (!mounted || run != _run) return;
        setState(() {
            _loading = false;
            _repricing = false;
            _gone = gone;
            _spotsLeft = spots;
            _quote = quote;
        });
    }

    void _choose(String code, int quantity) {
        _extras[code] = quantity;
        _notice = null;
        unawaited(_load());
    }

    void _backToCourse() => context.canPop()
        ? context.pop()
        : context.go(Uri(path: '/golf/${widget.slug}', queryParameters: {
            'players': '${widget.players}',
            'date': ?widget.date,
        }).toString());

    Map<String, String> _check(AppLocalizations t) => {
        if (_name.text.trim().isEmpty) 'name': t.golf_booking_leadNameRequired,
        if (_phone.text.trim().isEmpty)
            'phone': t.golf_booking_phoneRequired
        else if (!isPhoneNumber(_phone.text))
            'phone': t.golf_booking_phoneInvalid,
        if (_needsEmail && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_email.text.trim()))
            'email': t.golf_booking_contactEmailRequired,
    };

    Future<void> _submit() async {
        final t = AppLocalizations.of(context)!;
        final quote = _quote;
        if (quote == null || _busy || _repricing) return;
        final wrong = _check(t);
        setState(() {
            _wrong = wrong;
            _error = null;
            _notice = null;
        });
        if (wrong.isNotEmpty) return;
        setState(() => _busy = true);
        try {
            // The quote's lines, not the buttons: they are what the total was worked out from.
            final held = await golfApi.start(
                teeTimeId: widget.teeTimeId,
                players: widget.players,
                leadName: _name.text.trim(),
                contactPhone: '$_dialCode ${_phone.text.trim()}',
                playerNames: [
                    for (final o in _others)
                        if (o.text.trim().isNotEmpty) o.text.trim(),
                ],
                shown: quote.price,
                contactEmail: _needsEmail ? _email.text.trim() : null,
            );
            if (!mounted) return;
            if (held.clientSecret == null) return _toBooking(held.reference);
            setState(() => _held = held);
            // Counts the hold down, and puts the page to its end when it runs out.
            _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
            await _pay();
        } on ApiError catch (e) {
            if (!mounted) return;
            switch (e.code) {
                case 'PRICE_CHANGED':
                    // Never charged more than was shown: the new figures go up, and they decide.
                    setState(() {
                        _quote = quote.withPrice(RoundPrice.parse(e.body ?? const {}, quote.price));
                        _notice = t.golf_booking_priceChanged;
                    });
                case 'EXTRAS_UNAVAILABLE':
                    _notice = t.golf_booking_extrasUnavailable;
                    unawaited(_load());
                case 'NOT_ENOUGH_SPOTS' || 'TEE_TIME_UNAVAILABLE':
                    setState(() {
                        _gone = true;
                        _spotsLeft = (e.body?['spotsLeft'] as num?)?.toInt();
                    });
                default:
                    setState(() => _error = e.status == 429 ? t.golf_booking_tooMany : t.golf_booking_startError);
            }
        } catch (_) {
            if (mounted) setState(() => _error = t.golf_booking_startError);
        } finally {
            if (mounted) setState(() => _busy = false);
        }
    }

    Future<void> _pay() async {
        final held = _held!;
        final t = AppLocalizations.of(context)!;
        setState(() {
            _busy = true;
            _error = null;
        });
        try {
            await paymentGateway.payFor(
                clientSecret: held.clientSecret!,
                email: _needsEmail ? _email.text.trim() : widget.email ?? '',
                name: _name.text.trim(),
                phone: '$_dialCode ${_phone.text.trim()}',
            );
            // Authorised, or still processing: the booking page asks api-v2 which, and says.
            if (mounted) _toBooking(held.reference);
        } on PaymentCancelled {
            // Their own choice. The spots are still held, and the button is still there.
        } catch (_) {
            if (mounted) setState(() => _error = t.golf_booking_payFailed);
        } finally {
            if (mounted) setState(() => _busy = false);
        }
    }

    /// In place of this page: going back to a checkout already paid would find its time taken.
    void _toBooking(String reference) => context.pushReplacement('/golf/bookings/$reference');

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        return Scaffold(
            body: SafeArea(
                bottom: false,
                child: Column(
                    children: [
                        GolfBar(title: t.golf_booking_title, onBack: _backToCourse),
                        Expanded(
                            child: ListView(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                                children: _body(t),
                            ),
                        ),
                    ],
                ),
            ),
        );
    }

    List<Widget> _body(AppLocalizations t) {
        final quote = _quote;
        final left = _held?.holdExpiresAt.difference(DateTime.now()).inSeconds;
        if (_loading) {
            return const [
                Skeleton(height: 260, borderRadius: 16),
                SizedBox(height: 14),
                Skeleton(height: 320, borderRadius: 16),
            ];
        }
        if (_gone) {
            return [
                GolfState(
                    title: t.golf_booking_unavailableTitle,
                    body: _spotsLeft == null || _spotsLeft == 0
                        ? t.golf_booking_unavailableBody
                        : counted(t.golf_booking_tooFewSpots(_spotsLeft!), _spotsLeft!),
                    action: (t.golf_booking_pickAnother, _backToCourse),
                ),
            ];
        }
        if (quote == null) return [GolfState.failed(context, _load)];
        if (left != null && left <= 0) {
            return [
                GolfState(
                    icon: Icons.timer_off_outlined,
                    title: t.golf_booking_holdRanOutTitle,
                    body: t.golf_booking_holdRanOutBody,
                    action: (t.golf_booking_pickAnother, _backToCourse),
                ),
            ];
        }

        final c = context.colors;
        final held = _held;
        final until = quote.freeCancelUntil;
        final cancelBy = until != null && until.isAfter(DateTime.now())
            ? roundClock(until, quote.course.timezone)
            : null;
        final error = _error;
        final failed = Theme.of(context).colorScheme.error;
        return [
            RoundSummary(
                course: quote.course,
                startsAt: quote.startsAt,
                players: widget.players,
                price: held?.price ?? quote.price,
            ),
            if (!widget.signedIn)
                AppGradientButton(label: t.nav_signIn, onPressed: widget.onSignIn)
            else if (held != null)
                GolfPanel(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            Row(
                                children: [
                                    Icon(Icons.timer_outlined, size: 18, color: c.accent),
                                    const SizedBox(width: 8),
                                    Expanded(
                                        child: Text(
                                            t.golf_booking_holdTimer(
                                                '${left! ~/ 60}:${(left % 60).toString().padLeft(2, '0')}'),
                                            style: TextStyle(color: c.textSecondary),
                                        ),
                                    ),
                                ],
                            ),
                            const SizedBox(height: 14),
                            if (error != null) ...[
                                Text(error, style: TextStyle(color: failed)),
                                const SizedBox(height: 10),
                            ],
                            AppGradientButton(
                                label: _busy
                                    ? t.golf_booking_paying
                                    : t.golf_booking_payButton(golfMoney(held.price.total, held.price.currency)),
                                onPressed: _busy ? null : _pay,
                            ),
                        ],
                    ),
                )
            else ...[
                if (quote.offers.isNotEmpty) _extrasPanel(t, quote),
                _whoPanel(t),
                if (_notice != null)
                    GolfPanel(child: Text(_notice!, style: TextStyle(color: c.textPrimary))),
                if (error != null) ...[
                    Text(error, style: TextStyle(color: failed)),
                    const SizedBox(height: 10),
                ],
                AppGradientButton(
                    label: _busy ? t.golf_booking_starting : t.golf_booking_continue,
                    onPressed: _busy || _repricing ? null : _submit,
                ),
            ],
            const SizedBox(height: 14),
            Text(
                [
                    t.golf_booking_howItWorks,
                    if (cancelBy == null)
                        t.golf_booking_noFreeCancel
                    else
                        t.golf_booking_freeCancelUntil('${cancelBy.date} ${cancelBy.time}'),
                ].join(' '),
                style: TextStyle(fontSize: 13, height: 1.45, color: c.textMuted),
            ),
        ];
    }

    Widget _extrasPanel(AppLocalizations t, TeeQuote quote) {
        final c = context.colors;
        return GolfPanel(
            title: t.golf_booking_extrasHeading,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text(t.golf_booking_extrasHint, style: TextStyle(fontSize: 13, color: c.textMuted)),
                    for (final offer in quote.offers)
                        Builder(builder: (context) {
                            final name = extraName(t, offer.code);
                            final n = _extras[offer.code] ?? 0;
                            return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                    children: [
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                    Text(name, style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary)),
                                                    Text(
                                                        t.golf_booking_extraEach(golfMoney(offer.price, quote.price.currency)),
                                                        style: TextStyle(fontSize: 13, color: c.textMuted),
                                                    ),
                                                ],
                                            ),
                                        ),
                                        IconButton(
                                            tooltip: t.golf_booking_extraRemove(name),
                                            onPressed: n > 0 ? () => _choose(offer.code, n - 1) : null,
                                            icon: const Icon(Icons.remove_circle_outline_rounded),
                                        ),
                                        Text('$n', style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary)),
                                        IconButton(
                                            tooltip: t.golf_booking_extraAdd(name),
                                            onPressed: n < widget.players ? () => _choose(offer.code, n + 1) : null,
                                            icon: const Icon(Icons.add_circle_outline_rounded),
                                        ),
                                    ],
                                ),
                            );
                        }),
                ],
            ),
        );
    }

    Widget _whoPanel(AppLocalizations t) {
        final c = context.colors;
        Widget field(String label, TextEditingController text, {
            String? id,
            String? hint,
            TextInputType? keyboard,
            Iterable<String>? autofill,
        }) => TextField(
            key: id == null ? null : ValueKey('golf-$id'),
            controller: text,
            keyboardType: keyboard,
            autofillHints: autofill,
            onChanged: (_) {
                if (id != null && _wrong.containsKey(id)) setState(() => _wrong = {..._wrong}..remove(id));
            },
            decoration: InputDecoration(labelText: label, helperText: hint, helperMaxLines: 3, errorText: _wrong[id]),
        );

        return GolfPanel(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    field(
                        t.golf_booking_leadName, _name,
                        id: 'name', hint: t.golf_booking_leadNameHint, autofill: const [AutofillHints.name],
                    ),
                    const SizedBox(height: 14),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: DropdownButton<String>(
                                    value: _dialCode,
                                    underline: const SizedBox.shrink(),
                                    items: [
                                        // Canada and the US share +1, and each value may be listed once.
                                        for (final dial in {for (final d in dialCodes) d.dial, brandDialCode})
                                            DropdownMenuItem(value: dial, child: Text(dial)),
                                    ],
                                    onChanged: (v) => setState(() => _dialCode = v ?? _dialCode),
                                ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                                child: field(
                                    t.golf_booking_phone, _phone,
                                    id: 'phone',
                                    hint: t.golf_booking_phoneHint,
                                    keyboard: TextInputType.phone,
                                    autofill: const [AutofillHints.telephoneNumberNational],
                                ),
                            ),
                        ],
                    ),
                    if (_needsEmail) ...[
                        const SizedBox(height: 14),
                        field(
                            t.golf_booking_contactEmail, _email,
                            id: 'email',
                            hint: t.golf_booking_contactEmailHint,
                            keyboard: TextInputType.emailAddress,
                            autofill: const [AutofillHints.email],
                        ),
                    ],
                    if (_others.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(
                            t.golf_booking_otherPlayers,
                            style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary),
                        ),
                        Text(t.golf_booking_otherPlayersHint, style: TextStyle(fontSize: 13, color: c.textMuted)),
                        for (final (i, other) in _others.indexed) ...[
                            const SizedBox(height: 10),
                            field(t.golf_booking_playerN(i + 2), other),
                        ],
                    ],
                ],
            ),
        );
    }
}
