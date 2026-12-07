import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cheapest_go_mobile/shared/components/gallery_controls.dart';
import 'package:cheapest_go_mobile/features/hotels/api/checkout_api.dart';
import 'package:cheapest_go_mobile/shared/payments/payment_gateway.dart';
import 'package:cheapest_go_mobile/shared/errors/error_router.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_chrome.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/tips/tip_anchor.dart';
import 'package:cheapest_go_mobile/shared/tips/tip_overlay.dart';
import 'package:cheapest_go_mobile/shared/catalog/travel_catalog.dart';
import 'package:cheapest_go_mobile/shared/components/reports_bottom_bar.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/shared/lib/receipt_url.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/stores/ui_store.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// Paying for a stay, as V2's `/checkout` does it. See #41.
///
/// Three steps — details, payment, verification — and the bottom bar is absent throughout: a
/// form someone is paying through keeps the screen to itself, with its own way back and its
/// own action at the foot.
///
/// **The charged amount is the prebook price.** api-v2 locks a rate and answers with what the
/// supplier will honour, in the supplier's currency, and that figure goes to Stripe untouched.
/// The display currency converts prices everywhere else in this app; it stops here, because a
/// converted number is an estimate and a charge is not.
///
/// What this replaced: a form that waited 600 milliseconds, wrote a booking into a local
/// store and congratulated the guest. Nothing was reserved and no money moved.
class HotelCheckoutView extends StatefulWidget {
    const HotelCheckoutView({
        required this.hotelId,
        required this.roomId,
        this.catalog = travelCatalog,
        this.guest = _noGuest,
        this.onSignIn,
        super.key,
    });

    final String hotelId;

    /// The **Offer** chosen on the property page — what a prebook is made against.
    final String roomId;
    final TravelCatalog catalog;

    /// Who is booking. Supplied by the app layer; see [CheckoutGuest].
    final GuestLookup guest;

    /// Where "sign in" goes. Null leaves the prompt as a statement, which is what a screen
    /// mounted outside the router gets.
    final VoidCallback? onSignIn;

    @override
    State<HotelCheckoutView> createState() => _HotelCheckoutViewState();
}

/// Who is booking, as far as this screen needs to know.
///
/// Not read from the auth store: a feature may not reach into another feature, so the app
/// layer composes the two and hands the answer down. The checkout's interest in an account is
/// narrow — a name to prefill and whether api-v2 will accept a booking — and this is the whole
/// of it.
class CheckoutGuest {
    const CheckoutGuest({
        this.signedIn = false,
        this.email = '',
        this.firstName = '',
        this.lastName = '',
    });

    final bool signedIn;
    final String email;
    final String firstName;
    final String lastName;
}

/// Asked again whenever it matters, rather than captured once: someone can sign in partway
/// through this screen and come back to it.
typedef GuestLookup = CheckoutGuest Function();

CheckoutGuest _noGuest() => const CheckoutGuest();

enum _Step { details, payment, confirmed }

/// V2's checkout accent: `BRAND.primary`, which is Tailwind's blue-500 — so it comes from
/// the generated ramp rather than being typed out here again (ADR-0002).
const _accent = TwPalette.blue500;

/// V2's `GREEN`: the one colour on the confirmation that means "this happened". Not a
/// Tailwind stop and not a semantic role, so the generator has nothing to say about it — it
/// is V2's own constant, written out as the other four places in this app already write it.
const _green = Color(0xFF2FB67F);

class _HotelCheckoutViewState extends State<HotelCheckoutView> {
    final _form = GlobalKey<FormState>();
    final _firstName = TextEditingController();
    final _lastName = TextEditingController();
    final _email = TextEditingController();
    final _phone = TextEditingController();
    final _requests = TextEditingController();

    _Step _step = _Step.details;
    PrebookQuote? _quote;
    ConfirmOutcome? _outcome;

    /// What Stripe actually took, from the intent rather than from the quote.
    num? _charged;

    /// The booking row's id, once api-v2 has one. Null means no receipt to offer yet.
    String? _receiptId;
    bool _busy = false;
    String? _failure;

    /// A prebook is in flight and the rate is not confirmed yet.
    ///
    /// Separate from [_busy], which disables the action bar during a step the traveller
    /// started. This one runs before they have done anything at all.
    bool _quoting = false;

    /// The chosen offer was not in the catalogue, so no rate was ever asked for.
    ///
    /// Told apart from a refusal because the two want different words and different ways out.
    bool _rateGone = false;

    /// Whether the one automatic prebook has been asked for yet.
    ///
    /// Guards [_maybeConfirmRate], which `build` calls and which must therefore fire once
    /// rather than once per frame.
    bool _quoteRequested = false;

    @override
    void initState() {
        super.initState();
        final guest = widget.guest();
        if (guest.signedIn) {
            // Prefilled from the account, as V2 does: a guest who has signed in has already
            // told us this once.
            _email.text = guest.email;
            _firstName.text = guest.firstName;
            _lastName.text = guest.lastName;
        }
    }

    @override
    void dispose() {
        for (final controller in [_firstName, _lastName, _email, _phone, _requests]) {
            controller.dispose();
        }
        super.dispose();
    }

    Hotel? get _hotel => widget.catalog.hotel(widget.hotelId);

    /// The Offer being bought, found by the id the property page handed over.
    Offer? get _offer {
        for (final room in _hotel?.rooms ?? const <Room>[]) {
            for (final offer in room.buyableOffers) {
                if (offer.offerId == widget.roomId) return offer;
            }
        }
        return null;
    }

    Room? get _room {
        for (final room in _hotel?.rooms ?? const <Room>[]) {
            if (room.buyableOffers.any((o) => o.offerId == widget.roomId)) return room;
        }
        return null;
    }

    /// Asks for the rate once, as soon as there is somebody who could book it.
    ///
    /// Driven from `build` rather than `initState` because signing in is something that
    /// happens *on* this screen: the guest is re-read every build, and the moment it says
    /// somebody is there, the rate is worth locking.
    ///
    /// Signed out, nothing is asked at all. A quote is a live call to the supplier and a
    /// signed-out traveller cannot complete a booking anyway, so spending one on them was
    /// settled against before this — see the sign-in check in [_toPayment], and the test that
    /// holds `api.calls` empty. The form stays on screen for them, as it was.
    void _maybeConfirmRate() {
        if (_quoteRequested || !widget.guest().signedIn || _offer == null) return;
        _quoteRequested = true;
        // Set here, not in the callback, so the build that triggers this already draws the
        // waiting state instead of flashing a form or a refusal it knows nothing about yet.
        _quoting = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _confirmRate());
    }

    /// Locks the rate, on arrival rather than on submit.
    ///
    /// The supplier is the only thing that knows whether a room can actually be booked. A
    /// property page can list a room, priced and live, for a night the supplier will then
    /// refuse to valuate — its own search and its own quote disagree, and only the quote is
    /// binding. The refusal takes the better part of half a minute to arrive.
    ///
    /// This used to run from [_toPayment], after the form validated, so every traveller typed
    /// out a name, an email and a phone number before finding out — and on a refused rate,
    /// typed them for nothing. The form waits for this instead, which is the reasoning the
    /// sign-in check in [_toPayment] already follows, applied one step earlier.
    ///
    /// Not gated on being signed in. A quote is not a booking and api-v2 asks for no account
    /// to make one; asking in the other order would have somebody sign in only to learn the
    /// room was never available.
    Future<void> _confirmRate() async {
        // A missing offer is a different thing from a refused one and must not be dressed as
        // it: nothing was asked of the supplier, so "it would not confirm the rate" would be
        // untrue and the retry beside it would have nothing to retry. The rate is simply not
        // in the catalogue — stale, or a link held too long — and the way on is another room.
        final offer = _offer;
        if (offer == null) {
            setState(() => _rateGone = true);
            return;
        }

        setState(() {
            _quoting = true;
            _failure = null;
        });

        try {
            final quote = await _quoteFor(offer);
            if (!mounted) return;
            setState(() {
                _quote = quote;
                _quoting = false;
            });
        } catch (error) {
            if (!mounted) return;
            setState(() {
                _quoting = false;
                _failure = _readable(error);
            });
        }
    }

    /// The prebook call itself, apart from the state it moves so the two read separately.
    Future<PrebookQuote> _quoteFor(Offer offer) {
        // The currency the traveller is shopping in, not the supplier's: api-v2 converts
        // and prices in it, and the figure it answers with is the one that gets charged.
        //
        // `expectedTotal` has to be in that same currency. api-v2 compares it against its
        // own converted total — "the same kind of number", as its comment puts it — so
        // sending the supplier's figure made every booking look like a price rise: the
        // payment step announced "₩123 → ₩164,129" on a rate that had not moved (#74).
        //
        // Sent only when the conversion actually happened. `convertForDisplay` hands back
        // the source currency when live rates are missing, and a dollar amount offered as
        // the expected won total is worse than not answering: it would invent the same
        // false alarm this is here to stop.
        final shown = exchangeRates.convertForDisplay(
            offer.stayTotal,
            offer.currency,
            uiSettingsStore.displayCurrency,
        );
        final expected =
            shown.currency == uiSettingsStore.displayCurrency ? shown.amount : null;

        return checkoutApi.prebook(
            offerId: offer.offerId,
            currency: uiSettingsStore.displayCurrency,
            roomName: _room?.name,
            adults: tripSearchStore.adults,
            children: tripSearchStore.children,
            expectedTotal: expected,
        );
    }

    /// Moves to payment. The quote's own figure is what is shown from here on, including when
    /// the supplier has moved it.
    Future<void> _toPayment() async {
        if (!(_form.currentState?.validate() ?? false)) return;

        // api-v2 ties a booking to an account, so create-payment and confirm both require one.
        // Stopped here rather than at the moment someone taps Pay: a 401 after filling in a
        // form and reaching for a card is the worst place to learn you need to sign in.
        if (!widget.guest().signedIn) {
            widget.onSignIn?.call();
            return;
        }

        // The rate was locked on arrival, and without a quote the action bar offers no step
        // to take. This is the belt to that pair of braces.
        if (_quote == null) return;

        setState(() => _step = _Step.payment);
    }

    /// Takes the card, then books.
    ///
    /// The sheet is Stripe's own: it carries 3-D Secure, which is where a hand-rolled card
    /// form fails, and it never hands the number to this app.
    Future<void> _pay() async {
        final t = AppLocalizations.of(context)!;
        final quote = _quote;
        final hotel = _hotel;
        if (quote == null || hotel == null) return;

        // Whether payments are configured is the gateway's own business, so it says so and
        // this reports what it said. The view asking about a Stripe key would also mean no
        // test could ever reach the half of this screen that matters.
        setState(() {
            _busy = true;
            _failure = null;
        });

        try {
            // Who is staying goes with this call as well as with confirm, so api-v2 can
            // finish the booking from Stripe's own event if this app dies in between.
            final intent = await checkoutApi.createPayment(
                t: t,
                quote: quote,
                firstName: _firstName.text.trim(),
                lastName: _lastName.text.trim(),
                email: _email.text.trim(),
                checkIn: tripSearchStore.checkIn,
                checkOut: tripSearchStore.checkOut,
                holderPhone: _phone.text.trim(),
                propertyName: hotel.name,
                propertyImage: hotel.photos.isEmpty ? null : hotel.photos.first,
                roomName: _room?.name,
                adults: tripSearchStore.adults,
                children: tripSearchStore.children,
                specialRequests: _requests.text.trim(),
            );

            await paymentGateway.payFor(
                clientSecret: intent.clientSecret,
                email: _email.text.trim(),
                name: '${_firstName.text.trim()} ${_lastName.text.trim()}'.trim(),
                phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            );

            // Paid. The booking is made from here — api-v2 reserves with the supplier and
            // sends the confirmation email with the receipt, so nothing on this side has to.
            final outcome = await checkoutApi.confirm(
                t: t,
                paymentIntentId: intent.paymentIntentId,
                quote: quote,
                firstName: _firstName.text.trim(),
                lastName: _lastName.text.trim(),
                email: _email.text.trim(),
                checkIn: tripSearchStore.checkIn,
                checkOut: tripSearchStore.checkOut,
                holderPhone: _phone.text.trim(),
                propertyName: hotel.name,
                propertyImage: hotel.photos.isEmpty ? null : hotel.photos.first,
                roomName: _room?.name,
                adults: tripSearchStore.adults,
                children: tripSearchStore.children,
                specialRequests: _requests.text.trim(),
            );

            if (outcome.isConfirmed) {
                // #41 wrote a local row here so Trips would show the stay. #42 made Trips read
                // the server, which now has this booking, so that row would only be a
                // duplicate nobody could tell apart from the real one. See ADR-0003.

                // The receipt is addressed by the row's own id, not by the reference, so it
                // has to be looked up. After the screen has already been given its answer:
                // a booking is confirmed whether or not a PDF can be fetched for it.
                checkoutApi.findBookingId(outcome.reference).then((id) {
                    if (mounted && id != null) setState(() => _receiptId = id);
                });
            }

            if (!mounted) return;

            // Paid and not settled, with a reference to ask after: the confirmation screen
            // takes it from here (#50). V2's checkout polls in place; this one hands over to the
            // screen that does, so the answer that turns "confirming" into "booked" arrives
            // without anyone pressing anything — and `go`, not `push`, so back cannot return to
            // a form whose card has already been charged.
            final unsettled = outcome.state == ConfirmState.pending || outcome.state == ConfirmState.needsReview;
            if (unsettled && outcome.reference.isNotEmpty) {
                context.go('/booking/${Uri.encodeComponent(outcome.reference)}');
                return;
            }

            setState(() {
                _charged = intent.chargedTotal;
                _outcome = outcome;
                // Pending and needs-review are shown on the same screen as a confirmation,
                // not as an error: the card has been charged and a room may be held, so the
                // one thing this must never do is invite a second attempt.
                _step = outcome.state == ConfirmState.failed ? _Step.payment : _Step.confirmed;
                _failure = outcome.state == ConfirmState.failed ? outcome.message : null;
                _busy = false;
            });
        } on PaymentCancelled {
            // Not a failure: the traveller shut the sheet, and the checkout stays where it
            // was with nothing charged and nothing said.
            if (mounted) setState(() => _busy = false);
        } catch (error) {
            if (!mounted) return;
            setState(() {
                _busy = false;
                _failure = _readable(error);
            });
        }
    }

    /// Opens the receipt api-v2 generates — the same PDF the confirmation email carries.
    ///
    /// Handed to the browser rather than fetched: possession of the booking's id is the
    /// authorisation (ADR-0027), so no session travels with it, and the download, the share
    /// sheet and the print dialog are all the phone's own and better than anything here.
    Future<void> _openReceipt() async {
        final id = _receiptId;
        if (id == null) return;
        final url = bookingReceiptUri(apiUrl: env.webApiUrl, bookingId: id, type: ReceiptType.hotel);
        if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
            if (mounted) setState(() => _failure = 'Could not open the receipt.');
        }
    }

    /// Takes the translations: `errorMessage` falls back to its English literals when it is
    /// handed none, which is how a Korean checkout came to say "Session expired" (#75 again).
    /// Not static any more for the same reason — it needs this screen's context.
    String _readable(Object error) =>
        errorMessage(error, t: AppLocalizations.of(context)!);

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final skin = StaySkin.of(context);
        final hotel = _hotel;

        _maybeConfirmRate();

        // Only on the payment step, and only once there is a price to talk about. See #62.
        return TipScope(
            tip: _step == _Step.payment ? tipFor(t, TipAnchors.hotelCheckout) : null,
            ready: _quote?.display != null,
            child: Scaffold(
            backgroundColor: skin.surface,
            appBar: AppBar(
                backgroundColor: skin.surface,
                surfaceTintColor: Colors.transparent,
                leading: _step == _Step.confirmed
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        tooltip: _step == _Step.payment
                            ? t.checkout_backToBookingDetails
                            : t.common_goBack,
                        onPressed: () {
                            if (_step == _Step.payment) {
                                setState(() => _step = _Step.details);
                            } else if (context.canPop()) {
                                context.pop();
                            } else {
                                context.go('/');
                            }
                        },
                    ),
            ),
            body: hotel == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    children: [
                        _Progress(step: _step, skin: skin, t: t),
                        const SizedBox(height: 24),
                        if (_failure != null) ...[
                            _Failure(message: _failure!, skin: skin),
                            const SizedBox(height: 16),
                        ],
                        switch (_step) {
                            _Step.details => _details(t, skin),
                            _Step.payment => _payment(t, skin, hotel),
                            _Step.confirmed => _confirmed(t, skin),
                        },
                    ],
                ),
            // Reported for the same reason as the property page's bar: the checkout is pushed
            // outside the shell, so without this the support launcher floats at its no-bar
            // height and covers the button that pays.
            bottomNavigationBar: hotel == null || _step == _Step.confirmed
                ? null
                : ReportsBottomBar(
                    child: TipAnchor(
                    id: TipAnchors.hotelCheckout,
                    child: _Action(
                    // api-v2's figure, fee included — nothing is billed above it. Without one
                    // there is no price to name and nothing to press: the notice above says
                    // why, and the bar does not offer to charge a number nobody has.
                    label: _step == _Step.details
                        ? _quote == null && widget.guest().signedIn
                            ? t.checkout_confirmingFinalPrice
                            : t.checkout_continueToPayment
                        : _quote?.display == null
                            ? t.checkout_confirmingFinalPrice
                            : t.checkout_payNow(formatMoney(
                                _quote!.display!.chargedTotal,
                                _quote!.display!.currency,
                            )),
                    busy: _busy || _quoting,
                    // On the details step the rate has to be locked before there is a step to
                    // take: until it is there is no price, and on a refusal there never will
                    // be. Either way the bar says so rather than offering to continue.
                    //
                    // Signed out is the exception and stays live: no rate was asked for, and
                    // this is how somebody reaches the sign-in prompt [_toPayment] shows.
                    onPressed: _step == _Step.details
                        ? _quote == null && widget.guest().signedIn
                            ? null
                            : _toPayment
                        : _quote?.display == null
                            ? null
                            : _pay,
                ),
                ),
                ),
            ),
        );
    }

    Widget _details(AppLocalizations t, StaySkin skin) {
        // Nothing worth filling in until the supplier confirms the rate, and nothing worth
        // filling in at all if it will not. See [_confirmRate].
        //
        // Only for somebody signed in, because only for them was a rate ever asked for. A
        // signed-out traveller gets the form and the banner exactly as before: they are
        // stopped at [_toPayment] regardless, and no supplier call was spent on them.
        if (widget.guest().signedIn && (_quoting || _quote == null)) {
            // The heading stays. Only what sits under it is withheld, so the screen does not
            // empty itself and refill while the supplier is being asked.
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    _DetailsHeading(t: t, skin: skin),
                    const SizedBox(height: 20),
                    if (_quoting)
                        _ConfirmingRate(t: t, skin: skin)
                    else if (_rateGone)
                        _RateGone(t: t, skin: skin)
                    else
                        _RateRefused(t: t, skin: skin, onRetry: _confirmRate),
                ],
            );
        }

        return Form(
            key: _form,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    _DetailsHeading(t: t, skin: skin),
                    const SizedBox(height: 20),

                    // Signed out, the booking cannot be made: api-v2 ties it to an account.
                    // Said here rather than at the moment someone taps Pay.
                    if (!widget.guest().signedIn) ...[
                        _SignInBanner(t: t, skin: skin, onSignIn: widget.onSignIn),
                        const SizedBox(height: 20),
                    ],

                    Text(
                        t.checkout_userDetails_guest1,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: skin.muted,
                        ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                        children: [
                            Expanded(
                                child: _Field(
                                    controller: _firstName,
                                    label: t.checkout_userDetails_firstName,
                                    hint: 'e.g. John',
                                    required: true,
                                ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _Field(
                                    controller: _lastName,
                                    label: t.checkout_userDetails_lastName,
                                    hint: AppLocalizations.of(context)!.mobile_checkout_egLastName,
                                    required: true,
                                ),
                            ),
                        ],
                    ),
                    const SizedBox(height: 14),
                    _Field(
                        controller: _email,
                        label: t.checkout_userDetails_email,
                        hint: 'e.g. johndoe@gmail.com',
                        required: true,
                        keyboard: TextInputType.emailAddress,
                        validator: (value) {
                            final text = value?.trim() ?? '';
                            if (text.isEmpty) return '${t.checkout_userDetails_email} *';
                            // The confirmation and the receipt both go here, so a typo costs
                            // the guest the only record they have of the booking.
                            return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
                                ? null
                                : t.checkout_validation_emailInvalid;
                        },
                    ),
                    const SizedBox(height: 14),
                    _Field(
                        controller: _phone,
                        label: t.checkout_userDetails_phoneNumber,
                        hint: AppLocalizations.of(context)!.mobile_checkout_egPhone,
                        keyboard: TextInputType.phone,
                    ),
                    const SizedBox(height: 22),
                    Text(
                        t.checkout_specialRequests_title.toUpperCase(),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: skin.muted,
                        ),
                    ),
                    const SizedBox(height: 10),
                    _Field(
                        controller: _requests,
                        label: '',
                        hint: AppLocalizations.of(context)!.checkout_specialRequests_placeholder,
                        maxLines: 3,
                    ),
                ],
            ),
        );
    }

    Widget _payment(AppLocalizations t, StaySkin skin, Hotel hotel) {
        final quote = _quote!;
        final price = quote.display;
        final change = quote.priceChange;

        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(
                    t.checkout_paymentDetailsTitle,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: skin.title),
                ),
                const SizedBox(height: 20),

                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: skin.imageBg,
                        borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Row(
                                children: [
                                    Expanded(
                                        child: Text(
                                            hotel.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: skin.title,
                                            ),
                                        ),
                                    ),
                                    Text(
                                        // api-v2's figure in the traveller's currency. The
                                        // conversion is the server's; this screen never does
                                        // arithmetic on a price it is about to charge.
                                        price == null
                                            ? '—'
                                            : formatMoney(price.chargedTotal, price.currency),
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: skin.title,
                                        ),
                                    ),
                                ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                                '${formatDateRange(tripSearchStore.checkIn, tripSearchStore.checkOut)}'
                                ' · ${t.mobile_stay_nights(tripSearchStore.nights)}'
                                '${_room == null ? '' : ' · ${_room!.name}'}',
                                style: TextStyle(fontSize: 12.5, color: skin.muted),
                            ),
                        ],
                    ),
                ),

                if (price == null) ...[
                    const SizedBox(height: 14),
                    _Notice(
                        icon: Icons.info_outline_rounded,
                        message: t.checkout_confirmingFinalPrice,
                        skin: skin,
                    ),
                ],

                if (change != null) ...[
                    const SizedBox(height: 14),
                    // Said out loud, never charged quietly: the supplier answered with a
                    // different figure from the one on the property page.
                    _Notice(
                        icon: change.up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                        message: change.up
                            ? t.mobile_checkout_priceWentUp(
                                formatMoney(change.previous, change.currency),
                                formatMoney(change.current, change.currency))
                            : t.mobile_checkout_priceCameDown(
                                formatMoney(change.previous, change.currency),
                                formatMoney(change.current, change.currency)),
                        skin: skin,
                    ),
                ],

                if (quote.substitutedRoomName != null) ...[
                    const SizedBox(height: 14),
                    // A different room from the one that was picked. Before paying, not after.
                    _Notice(
                        icon: Icons.swap_horiz_rounded,
                        message: t.mobile_checkout_roomSubstituted(quote.substitutedRoomName!),
                        skin: skin,
                    ),
                ],

                if (price != null && price.serviceFee > 0) ...[
                    const SizedBox(height: 14),
                    _Notice(
                        icon: Icons.receipt_long_rounded,
                        message: t.mobile_checkout_stayPlusFee(
                            formatMoney(price.total, price.currency),
                            formatMoney(price.serviceFee, price.currency)),
                        skin: skin,
                    ),
                ],

                const SizedBox(height: 18),
                Text(
                    t.checkout_paymentInfo,
                    style: TextStyle(fontSize: 13, color: skin.muted),
                ),
            ],
        );
    }

    /// Booked, or paid for and not settled yet. Never an invitation to pay again.
    ///
    /// V2's confirmation page, element for element: the stamped badge, the reference in the
    /// accent, the receipt card with the stay in it, and the three actions. The one departure
    /// is the receipt — V2 prints the page, which a phone cannot do, so this opens the PDF
    /// api-v2 generates, the same document that was emailed.
    Widget _confirmed(AppLocalizations t, StaySkin skin) {
        final outcome = _outcome!;
        final booked = outcome.isConfirmed;
        final hotel = _hotel;
        final price = _quote?.display;
        final nights = tripSearchStore.nights;
        final paid = _charged ?? price?.chargedTotal;

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                // ── The stamp ──
                Center(
                    child: Column(
                        children: [
                            Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                    // Not the brand blue: green is the one colour on this
                                    // screen that means "this happened", and V2 stamps it.
                                    color: booked ? _green : const Color(0xFFF59E0B),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 3),
                                ),
                                child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                        Icon(
                                            booked ? Icons.check_rounded : Icons.schedule_rounded,
                                            size: 24,
                                            color: Colors.white,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                            booked ? t.checkout_booked : 'PAID',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.72,
                                                color: Colors.white,
                                            ),
                                        ),
                                    ],
                                ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                                booked ? t.checkout_allSet : 'Your payment went through',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w600,
                                    color: skin.title,
                                ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                                booked
                                    // api-v2 sends it, receipt attached; this only says where.
                                    ? t.checkout_receiptSent(_email.text.trim())
                                    : t.mobile_checkout_doNotPayAgain(outcome.message, _email.text.trim()),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, height: 1.5, color: skin.muted),
                            ),
                        ],
                    ),
                ),
                const SizedBox(height: 28),

                // ── The reference ──
                if (outcome.reference.isNotEmpty) ...[
                    Text(
                        t.checkout_bookingReference,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: skin.muted,
                        ),
                    ),
                    const SizedBox(height: 4),
                    // Selectable: it is the one thing on this screen somebody needs to copy.
                    SelectableText(
                        outcome.reference,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.76,
                            color: _accent,
                        ),
                    ),
                    const SizedBox(height: 28),
                ],

                // ── The receipt card ──
                if (hotel != null)
                    Container(
                        decoration: BoxDecoration(
                            color: skin.imageBg,
                            border: Border.all(color: skin.hairline),
                            borderRadius: BorderRadius.circular(24),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                if (hotel.photos.isNotEmpty)
                                    SizedBox(
                                        height: 180,
                                        width: double.infinity,
                                        child: Image(
                                            image: CachedNetworkImageProvider(hotel.photos.first),
                                            fit: BoxFit.cover,
                                            // The one picture on the screen where somebody is
                                            // about to pay. It should not be a blank panel
                                            // while it arrives.
                                            loadingBuilder: galleryLoadingBuilder(GalleryLoading(
                                                background: skin.imageBg,
                                                icon: Icons.apartment_rounded,
                                                iconColor: skin.muted,
                                            )),
                                            errorBuilder: (_, _, _) => ColoredBox(
                                                color: skin.imageBg,
                                                child: Icon(
                                                    Icons.apartment_rounded,
                                                    size: 40,
                                                    color: skin.muted,
                                                ),
                                            ),
                                        ),
                                    ),
                                Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(
                                                hotel.name,
                                                style: TextStyle(
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.w800,
                                                    color: skin.title,
                                                ),
                                            ),
                                            if ((hotel.address ?? '').isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                        Icon(Icons.place_outlined, size: 12, color: skin.muted),
                                                        const SizedBox(width: 5),
                                                        Expanded(
                                                            child: Text(
                                                                hotel.address!,
                                                                style: TextStyle(fontSize: 12, color: skin.muted),
                                                            ),
                                                        ),
                                                    ],
                                                ),
                                            ],
                                            const SizedBox(height: 20),
                                            Divider(height: 1, color: skin.hairline),
                                            const SizedBox(height: 20),

                                            // The stay, two by two, as V2 lays it out.
                                            Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                    Expanded(
                                                        child: _Fact(
                                                            label: t.checkout_checkIn,
                                                            value: formatShortDate(tripSearchStore.checkIn),
                                                            note: formatDayDate(tripSearchStore.checkIn),
                                                            icon: Icons.calendar_today_rounded,
                                                            skin: skin,
                                                        ),
                                                    ),
                                                    const SizedBox(width: 24),
                                                    Expanded(
                                                        child: _Fact(
                                                            label: t.checkout_checkOut,
                                                            value: formatShortDate(tripSearchStore.checkOut),
                                                            note: formatDayDate(tripSearchStore.checkOut),
                                                            icon: Icons.calendar_today_rounded,
                                                            skin: skin,
                                                        ),
                                                    ),
                                                ],
                                            ),
                                            const SizedBox(height: 16),
                                            Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                    Expanded(
                                                        child: _Fact(
                                                            label: t.checkout_guestLabel,
                                                            value: '${_firstName.text.trim()} '
                                                                '${_lastName.text.trim()}'.trim(),
                                                            note: t.checkout_guestsCount(tripSearchStore.adults),
                                                            icon: Icons.person_outline_rounded,
                                                            skin: skin,
                                                        ),
                                                    ),
                                                    const SizedBox(width: 24),
                                                    Expanded(
                                                        child: _Fact(
                                                            label: t.checkout_success_room,
                                                            value: _room?.name ?? t.checkout_roomFallback,
                                                            note: t.checkout_nightsCount(nights),
                                                            skin: skin,
                                                        ),
                                                    ),
                                                ],
                                            ),
                                            const SizedBox(height: 20),
                                            Divider(height: 1, color: skin.hairline),
                                            const SizedBox(height: 20),

                                            // ── What was paid ──
                                            Text(
                                                t.checkout_priceBreakdown,
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.88,
                                                    color: skin.muted,
                                                ),
                                            ),
                                            const SizedBox(height: 12),
                                            if (price != null && nights > 0 && price.total > 0)
                                                _Line(
                                                    label: '${formatMoney(price.total / nights, price.currency)}'
                                                        ' × ${t.checkout_nightsCount(nights)}',
                                                    value: formatMoney(price.total, price.currency),
                                                    skin: skin,
                                                ),
                                            if (price != null && price.serviceFee > 0)
                                                _Line(
                                                    label: t.checkout_serviceFee,
                                                    value: formatMoney(price.serviceFee, price.currency),
                                                    skin: skin,
                                                ),
                                            const SizedBox(height: 12),
                                            Divider(height: 1, color: skin.hairline),
                                            const SizedBox(height: 12),
                                            Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                    Flexible(
                                                        child: Text(
                                                            t.checkout_totalPaid,
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                                fontSize: 18,
                                                                fontWeight: FontWeight.w800,
                                                                color: skin.title,
                                                            ),
                                                        ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Text(
                                                        paid == null
                                                            ? '—'
                                                            : formatMoney(paid, price?.currency ?? 'USD'),
                                                        style: const TextStyle(
                                                            fontSize: 18,
                                                            fontWeight: FontWeight.w800,
                                                            color: _green,
                                                        ),
                                                    ),
                                                ],
                                            ),
                                        ],
                                    ),
                                ),
                            ],
                        ),
                    ),
                const SizedBox(height: 28),

                // ── The three actions ──
                // The receipt is offered only once api-v2 has a row to address it to; until
                // then the emailed copy is the one that exists, and a button that 404s is
                // worse than no button.
                if (_receiptId != null)
                    Center(
                        child: OutlinedButton.icon(
                            onPressed: _openReceipt,
                            icon: const Icon(Icons.download_rounded, size: 15),
                            style: OutlinedButton.styleFrom(
                                foregroundColor: skin.title,
                                side: BorderSide(color: skin.hairline, width: 1.5),
                                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                                shape: const StadiumBorder(),
                            ),
                            label: Text(
                                t.checkout_success_downloadReceipt,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                        ),
                    ),
                const SizedBox(height: 12),
                Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                        Flexible(
                            child: _Pill(
                                label: t.checkout_planAnotherTrip,
                                filled: true,
                                skin: skin,
                                onPressed: () => context.go('/'),
                            ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                            child: _Pill(
                                label: t.checkout_success_viewMyTrips,
                                filled: false,
                                skin: skin,
                                onPressed: () => context.go('/trips'),
                            ),
                        ),
                    ],
                ),
            ],
        );
    }
}

/// One labelled fact in the receipt card: a small caps label, the fact, and a quieter note.
class _Fact extends StatelessWidget {
    const _Fact({
        required this.label,
        required this.value,
        required this.note,
        required this.skin,
        this.icon,
    });

    final String label;
    final String value;
    final String note;
    final StaySkin skin;
    final IconData? icon;

    @override
    Widget build(BuildContext context) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(
                    label,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: skin.muted,
                    ),
                ),
                const SizedBox(height: 4),
                Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        if (icon != null) ...[
                            Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(icon, size: 13, color: _accent),
                            ),
                            const SizedBox(width: 6),
                        ],
                        Expanded(
                            child: Text(
                                value,
                                style: TextStyle(
                                    fontSize: 14,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700,
                                    color: skin.title,
                                ),
                            ),
                        ),
                    ],
                ),
                const SizedBox(height: 2),
                Text(note, style: TextStyle(fontSize: 11, color: skin.muted)),
            ],
        );
    }
}

/// A line of the price breakdown.
class _Line extends StatelessWidget {
    const _Line({required this.label, required this.value, required this.skin});

    final String label;
    final String value;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) {
        return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                    Flexible(child: Text(label, style: TextStyle(fontSize: 13, color: skin.muted))),
                    Text(
                        value,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: skin.muted),
                    ),
                ],
            ),
        );
    }
}

/// One of the two rounded actions under the receipt: the brand gradient, or an outline.
class _Pill extends StatelessWidget {
    const _Pill({
        required this.label,
        required this.filled,
        required this.skin,
        required this.onPressed,
    });

    final String label;
    final bool filled;
    final StaySkin skin;
    final VoidCallback onPressed;

    @override
    Widget build(BuildContext context) {
        final text = Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: filled ? skin.chipText : skin.title,
            ),
        );

        if (!filled) {
            return OutlinedButton(
                onPressed: onPressed,
                style: OutlinedButton.styleFrom(
                    side: BorderSide(color: skin.hairline, width: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: const StadiumBorder(),
                ),
                child: text,
            );
        }

        return Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
                onTap: onPressed,
                borderRadius: BorderRadius.circular(999),
                child: Ink(
                    decoration: BoxDecoration(
                        gradient: StaySkin.chipGradient,
                        borderRadius: BorderRadius.circular(999),
                    ),
                    child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
                        alignment: Alignment.center,
                        child: text,
                    ),
                ),
            ),
        );
    }
}

/// Details, Payment, Verification — numbered, with the one in hand filled.
class _Progress extends StatelessWidget {
    const _Progress({required this.step, required this.skin, required this.t});

    final _Step step;
    final StaySkin skin;
    final AppLocalizations t;

    @override
    Widget build(BuildContext context) {
        final labels = [t.checkout_steps_details, t.checkout_steps_payment, t.checkout_steps_verification];

        return Row(
            children: [
                for (var i = 0; i < labels.length; i++) ...[
                    if (i > 0)
                        Expanded(
                            child: Container(
                                height: 1,
                                margin: const EdgeInsets.symmetric(horizontal: 8),
                                color: skin.hairline,
                            ),
                        ),
                    Column(
                        children: [
                            Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                    color: i <= step.index ? const Color(0xFF2563EB) : null,
                                    shape: BoxShape.circle,
                                    border: i <= step.index ? null : Border.all(color: skin.hairline),
                                ),
                                child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: i <= step.index ? Colors.white : skin.muted,
                                    ),
                                ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                                labels[i],
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: i == step.index ? FontWeight.w700 : FontWeight.w500,
                                    color: i == step.index ? skin.title : skin.muted,
                                ),
                            ),
                        ],
                    ),
                ],
            ],
        );
    }
}

class _Field extends StatelessWidget {
    const _Field({
        required this.controller,
        required this.label,
        required this.hint,
        this.required = false,
        this.keyboard,
        this.maxLines = 1,
        this.validator,
    });

    final TextEditingController controller;
    final String label;
    final String hint;
    final bool required;
    final TextInputType? keyboard;
    final int maxLines;
    final String? Function(String?)? validator;

    @override
    Widget build(BuildContext context) {
        final skin = StaySkin.of(context);

        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                if (label.isNotEmpty) ...[
                    Text.rich(
                        TextSpan(
                            text: label,
                            children: required
                                ? [const TextSpan(text: ' *', style: TextStyle(color: Color(0xFFDC2626)))]
                                : null,
                        ),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: skin.title),
                    ),
                    const SizedBox(height: 6),
                ],
                TextFormField(
                    controller: controller,
                    keyboardType: keyboard,
                    maxLines: maxLines,
                    decoration: InputDecoration(hintText: hint),
                    validator: validator ??
                        (required
                            ? (value) => (value?.trim().isEmpty ?? true) ? '$label *' : null
                            : null),
                ),
            ],
        );
    }
}

class _SignInBanner extends StatelessWidget {
    const _SignInBanner({required this.t, required this.skin, required this.onSignIn});

    final AppLocalizations t;
    final StaySkin skin;

    /// Null outside the router: the prompt still explains why, with nowhere to go.
    final VoidCallback? onSignIn;

    @override
    Widget build(BuildContext context) {
        return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: skin.imageBg,
                borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
                children: [
                    Expanded(
                        child: Text(
                            t.checkout_signInToComplete,
                            style: TextStyle(fontSize: 13.5, color: skin.title),
                        ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(onPressed: onSignIn, child: Text(t.checkout_signInArrow)),
                ],
            ),
        );
    }
}

class _Notice extends StatelessWidget {
    const _Notice({required this.icon, required this.message, required this.skin});

    final IconData icon;
    final String message;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) {
        return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Icon(icon, size: 16, color: skin.muted),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(message, style: TextStyle(fontSize: 12.5, height: 1.45, color: skin.muted)),
                ),
            ],
        );
    }
}

/// The details step's title and its one line of explanation.
///
/// Its own widget because the step has three faces — the form, the wait for a rate, and a
/// rate that was refused — and the heading is the same on all of them. Drawing it once keeps
/// the screen from emptying and refilling as they swap.
class _DetailsHeading extends StatelessWidget {
    const _DetailsHeading({required this.t, required this.skin});

    final AppLocalizations t;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(
                    t.checkout_completeYourBooking,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: skin.title),
                ),
                const SizedBox(height: 6),
                Text(
                    t.checkout_whosCheckingInYou,
                    style: TextStyle(fontSize: 16, color: skin.muted),
                ),
            ],
        );
    }
}

/// Stands where the form will be, while the supplier confirms the rate.
///
/// Without it the details step would be a heading over empty space, and nobody would know
/// anything was being done on their behalf.
class _ConfirmingRate extends StatelessWidget {
    const _ConfirmingRate({required this.t, required this.skin});

    final AppLocalizations t;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Row(
                    children: [
                        const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(
                                t.checkout_confirmingFinalPrice,
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: skin.title,
                                ),
                            ),
                        ),
                    ],
                ),
            ],
        );
    }
}

/// Stands where the form will be, when the chosen rate is not in the catalogue at all.
///
/// No retry: nothing was asked of anybody, so there is nothing to ask again. The only way on
/// is a different room, which is the one button.
class _RateGone extends StatelessWidget {
    const _RateGone({required this.t, required this.skin});

    final AppLocalizations t;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(
                    t.checkout_unavailable_title,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: skin.title),
                ),
                const SizedBox(height: 8),
                Text(
                    t.checkout_unavailable_description,
                    style: TextStyle(fontSize: 15, height: 1.45, color: skin.muted),
                ),
                const SizedBox(height: 18),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _accent),
                    onPressed: () {
                        if (context.canPop()) {
                            context.pop();
                        } else {
                            context.go('/');
                        }
                    },
                    child: Text(t.checkout_unavailable_chooseAnother),
                ),
            ],
        );
    }
}

/// Stands where the form will be, when the supplier would not confirm the rate.
///
/// Two ways on, and the other rooms lead. A refusal is usually about this rate rather than
/// the hotel, and a retry that cannot succeed costs another half-minute to find that out —
/// but an expired quote arrives here too and does recover, so the retry stays.
class _RateRefused extends StatelessWidget {
    const _RateRefused({required this.t, required this.skin, required this.onRetry});

    final AppLocalizations t;
    final StaySkin skin;
    final VoidCallback onRetry;

    @override
    Widget build(BuildContext context) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(
                    t.checkout_supplierDown_title,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: skin.title),
                ),
                const SizedBox(height: 8),
                Text(
                    t.checkout_supplierDown_description,
                    style: TextStyle(fontSize: 15, height: 1.45, color: skin.muted),
                ),
                const SizedBox(height: 18),
                Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                        FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: _accent),
                            onPressed: () {
                                if (context.canPop()) {
                                    context.pop();
                                } else {
                                    context.go('/');
                                }
                            },
                            child: Text(t.checkout_unavailable_chooseAnother),
                        ),
                        TextButton(
                            onPressed: onRetry,
                            child: Text(t.checkout_supplierDown_retry),
                        ),
                    ],
                ),
            ],
        );
    }
}

class _Failure extends StatelessWidget {
    const _Failure({required this.message, required this.skin});

    final String message;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) {
        return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0x14DC2626),
                borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(
                            message,
                            style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFFDC2626)),
                        ),
                    ),
                ],
            ),
        );
    }
}

/// The one action, pinned to the foot — and the only thing down there, since the bottom bar
/// is absent on this screen.
class _Action extends StatelessWidget {
    const _Action({required this.label, required this.busy, required this.onPressed});

    final String label;
    final bool busy;

    /// Null when there is nothing to press: a quote api-v2 could not price has no figure to
    /// charge, and offering to charge it anyway is the one thing this screen must not do.
    final VoidCallback? onPressed;

    @override
    Widget build(BuildContext context) {
        final skin = StaySkin.of(context);

        return Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + MediaQuery.viewPaddingOf(context).bottom),
            child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                    onTap: busy ? null : onPressed,
                    borderRadius: BorderRadius.circular(999),
                    child: Ink(
                        decoration: BoxDecoration(
                            gradient: StaySkin.chipGradient,
                            borderRadius: BorderRadius.circular(999),
                        ),
                        child: Container(
                            height: 54,
                            alignment: Alignment.center,
                            child: busy
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                                : Text(
                                    label,
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: skin.chipText,
                                    ),
                                ),
                        ),
                    ),
                ),
            ),
        );
    }
}
