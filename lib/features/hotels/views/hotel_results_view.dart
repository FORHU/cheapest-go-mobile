import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/hotels/components/ph_areas_credit.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_chrome.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_filters_sheet.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_list_card.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_map.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_map_card.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_status.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_top_bar.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/recommendations/recommendation_requests.dart';
import 'package:cheapest_go_mobile/shared/recommendations/recommendations_strip.dart';
import 'package:cheapest_go_mobile/shared/tips/tip_anchor.dart';
import 'package:cheapest_go_mobile/shared/tips/tip_overlay.dart';
import 'package:cheapest_go_mobile/shared/catalog/travel_catalog.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/shared/stores/ui_store.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';

/// The stays a search found, as V2's `/search` shows them. See #39.
///
/// A map, with the results standing on it and a rail of cards along the bottom — not a list
/// with a map behind a tab. V2 chose that because where a stay is answers most of what a
/// person is deciding, and the mobile port keeps it.
///
/// What this replaced: a list of stays near the searched *arrival airport*, ordered by
/// distance to a terminal. That was v1's question. V2 asks about a destination, and a
/// destination has no terminal to be near.
class HotelResultsView extends StatefulWidget {
    const HotelResultsView({this.catalog = travelCatalog, this.showBack = true, this.hotelId, this.hotelName, super.key});

    final TravelCatalog catalog;
    final String? hotelId;
    final String? hotelName;

    /// False when shown inside a tab rather than opened as a page.
    final bool showBack;

    @override
    State<HotelResultsView> createState() => _HotelResultsViewState();
}

class _HotelResultsViewState extends State<HotelResultsView> {
    StayFilters _filters = const StayFilters();
    bool _mapView = true;
    /// The **Stay Card**'s own state. The map draws the card (ADR-0008), so this screen's part
    /// is to say which stay it stands for and to let the map have it.
    late final _card = StayCardModel(catalog: widget.catalog);
    bool _loading = false;
    bool _failed = false;
    String? _selectedId;
    Hotel? _namedHotel;
    int _request = 0;


    String? _lastLoadedCode;
    DateTime? _lastCheckIn;
    DateTime? _lastCheckOut;
    int? _lastAdults;
    int? _lastChildren;

    @override
    void initState() {
        super.initState();
        _fetchIfNeeded();
        // Prices may not be shown in the currency a person chose until the rates are known,
        // so ask for them as the screen opens rather than when something first needs one.
        exchangeRates.refresh();
    }

    @override
    void dispose() {
        _card.dispose();
        super.dispose();
    }

    void _fetchIfNeeded({bool force = false}) {
        final s = tripSearchStore;
        if (!force &&
            _lastLoadedCode == _searchKey &&
            _lastCheckIn == s.checkIn &&
            _lastCheckOut == s.checkOut &&
            _lastAdults == s.adults && _lastChildren == s.children) {
            return;
        }
        if (_lastLoadedCode != _searchKey) _filters = _filters.copyWith(nearby: false);
        _lastLoadedCode = _searchKey;
        _lastCheckIn = s.checkIn;
        _lastCheckOut = s.checkOut;
        _lastAdults = s.adults;
        _lastChildren = s.children;

        _loading = true;
        _failed = false;
        _selectedId = null;
        _card.show(null);
        final id = widget.hotelId;
        if (id != null) {
            _namedHotel = null;
            _loadNamedHotel(id, ++_request);
            return;
        }
        final request = ++_request;
        widget.catalog
            .fetchHotels(
                s.airportCode,
                checkIn: s.checkIn,
                checkOut: s.checkOut,
                adults: s.adults,
                children: s.children,
                at: s.destination,
                nearby: _filters.nearby,
                // The answer arrives in phases and this is every phase after the first. The
                // list itself lives in the catalogue, which `_pricedStays` reads straight through to,
                // so there is nothing to carry here, only the fact that it changed.
                onUpdate: () { if (mounted && request == _request) setState(() {}); },
            )
            .then((_) {
                if (!mounted || request != _request) return;
                setState(() => _loading = false);
                _collectTheRest(s);
            })
            .catchError((_) {
                // Asked and could not be told, which is a different answer from "none here".
                if (mounted && request == _request) {
                    setState(() {
                        _loading = false;
                        _failed = true;
                    });
                }
            });
    }

    Future<void> _loadNamedHotel(String id, int request) async {
        final s = tripSearchStore;
        try {
            final hotel = await widget.catalog.fetchHotel(id, checkIn: s.checkIn, checkOut: s.checkOut,
                adults: s.adults, children: s.children);
            if (!mounted || request != _request) return;
            setState(() {
                _loading = false;
                _failed = hotel?.ratesFailed ?? false;
                _namedHotel = hotel;
                if (hotel != null && hotel.priceKnown && !_failed && !hotel.maintenance) {
                    _filters = const StayFilters();
                    _mapView = true;
                    _selectedId = id;
                    _card.show(hotel, hasDetail: true);
                }
            });
        } catch (_) {
            if (mounted && request == _request) setState(() { _loading = false; _failed = true; });
        }
    }

    /// The stays that were still being collected when the first answer came back.
    ///
    /// api-v2 can answer a city after the first of several supplier rounds — about a third of
    /// the stays, in about a third of the time — and finish the rest behind the response. It
    /// says so with `completionDue`, and the only thing owed here is to ask once more when
    /// that time is up. The second ask is served from the server's cache, so it costs the
    /// supplier nothing and returns in a fraction of a second.
    ///
    /// Deliberately quiet: no spinner, no jump. The stays already on screen are live and
    /// bookable, and the rest simply appear beneath them. Putting the screen back into a
    /// loading state would throw away the speed this exists to buy.
    ///
    /// Only one attempt. If the completion is still not ready, the person is looking at a
    /// real, usable answer — and a filter change or a pull refreshes it anyway.
    Future<void> _collectTheRest(TripSearchStore s) async {
        final due = widget.catalog.completionDue(_searchKey);
        if (due == null) return;

        await Future<void>.delayed(due);
        if (!mounted) return;

        final before = _pricedStays.length;
        await widget.catalog.fetchHotels(
            s.airportCode,
            checkIn:  s.checkIn,
            checkOut: s.checkOut,
            adults: s.adults,
            children: s.children,
            at:       s.destination,
            nearby: _filters.nearby,
        ).catchError((_) => <Hotel>[]);
        if (!mounted) return;

        // Rebuilt from the catalogue, as the first answer was — `_pricedStays` reads through to it.
        setState(() {});
        debugPrint('[stays] completion collected: $before -> ${_pricedStays.length}');
    }

    /// Which search these results belong to: the destination a person chose, or the airport
    /// when they have not chosen one. A city suggestion carries no IATA code, so keying on the
    /// airport would answer Seoul with Manila.
    String get _searchKey => widget.hotelId ?? tripSearchStore.destination?.id ?? tripSearchStore.airportCode;

    /// The catalog also holds properties still awaiting a supplier rate. Only priced
    /// stays belong in the results, including pins, counts and the price filter.
    Iterable<Hotel> get _pricedStays {
        if (widget.hotelId == null) return widget.catalog.hotelsNear(_searchKey).where((h) => h.priceKnown);
        final hotel = _namedHotel;
        return hotel != null && hotel.priceKnown && !hotel.maintenance && !_failed ? [hotel] : [];
    }

    double get _priceFloor =>
        _pricedStays.isEmpty ? 0 : _pricedStays.map((h) => h.fromRate.toDouble()).reduce((a, b) => a < b ? a : b);

    double get _priceCeiling =>
        _pricedStays.isEmpty ? 0 : _pricedStays.map((h) => h.fromRate.toDouble()).reduce((a, b) => a > b ? a : b);

    List<Hotel> _apply(StayFilters f) {
        final list = _pricedStays.where((h) {
            // The catalog scores stays out of ten and V2 filters by stars out of five, so a
            // score is halved to be compared — not rounded first, or a 7.9 would miss four
            // stars by a tenth it was never measured to.
            if (f.stars.isNotEmpty && !f.stars.contains((h.score / 2).ceil().clamp(1, 5))) return false;
            if (h.fromRate < f.minPrice || h.fromRate > f.maxPrice) return false;
            return true;
        }).toList();

        switch (f.sort) {
            case StaySort.recommended:
                // V2 leaves the supplier's order alone for this one: it is the order the
                // results arrived in, not an order computed here.
                break;
            case StaySort.priceLow:
                list.sort((a, b) => a.fromRate.compareTo(b.fromRate));
            case StaySort.priceHigh:
                list.sort((a, b) => b.fromRate.compareTo(a.fromRate));
            case StaySort.rating:
                list.sort((a, b) => b.score.compareTo(a.score));
            case StaySort.mostReviewed:
                list.sort((a, b) => b.reviews.compareTo(a.reviews));
        }
        return list;
    }

    Future<void> _openFilters() async {
        final chosen = await showModalBottomSheet<StayFilters>(
            context: context,
            isScrollControlled: true,
            showDragHandle: false,
            builder: (_) => StayFiltersSheet(
                filters: _filters,
                offerNearby: widget.hotelId == null && tripSearchStore.destination?.canIncludeNearby == true,
                priceFloor: _priceFloor,
                priceCeiling: _priceCeiling,
                matching: (f) => _apply(f).length,
                currency: uiSettingsStore.displayCurrency,
            ),
        );
        if (chosen == null || !mounted) return;
        final areaChanged = chosen.nearby != _filters.nearby;
        setState(() {
            _filters = chosen;
            if (areaChanged) _fetchIfNeeded(force: true);
        });
    }

    /// A pin was pressed.
    ///
    /// Pressing the pin of the stay already showing opens it, rather than closing the card.
    /// That is the client's own wording — "if clicked again will route to the property page"
    /// — and it is the one place this screen deliberately parts from V2, where a second click
    /// toggles the popup shut (`search/page.tsx:1060`). The map tap below is what dismisses,
    /// so nothing is unreachable.
    void _select(Hotel hotel) {
        if (_selectedId == hotel.id) {
            _openStay(hotel);
            return;
        }
        _card.show(hotel, hasDetail: widget.hotelId != null);
        setState(() => _selectedId = hotel.id);
    }

    /// Closes the card, from the map or from the card's own close control.
    ///
    /// Asks the card as well as the selection, rather than the selection alone. The two are
    /// set together and cleared together, so they should never disagree — but when they did,
    /// a dismissal guarded only by the selection returned without doing anything and the card
    /// could not be closed at all. Whatever is still showing is what has to go.
    void _dismiss() {
        if (_selectedId == null && _card.hotel == null) return;
        _card.show(null);
        setState(() => _selectedId = null);
    }


    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;

        return ListenableBuilder(
            listenable: Listenable.merge([tripSearchStore, uiSettingsStore, exchangeRates]),
            builder: (context, _) {
                _fetchIfNeeded();
                final s = tripSearchStore;
                final shown = _apply(_filters);
                final currency = uiSettingsStore.displayCurrency;
                final state = widget.hotelId == null ? widget.catalog.availability(_searchKey) : StayAvailability.complete;
                final waitingForPrices = _loading ||
                    (!_failed && shown.isEmpty && state == StayAvailability.checking);
                final offline = widget.hotelId == null && widget.catalog.isOfflineData(_searchKey);
                final partial = state == StayAvailability.partial;
                final notice = offline ? t.mobile_hotels_savedPrices : partial ? t.search_v2_partialAvailability : null;

                // A map of stays none of which has a place on it is not a map.
                //
                // Where a stay is comes from this app's own hotel content, and a supplier can
                // answer with stays we hold no content for — a live Seoul search returned 287
                // of them and not one carried a coordinate. The map then framed nothing, left
                // the camera wherever Mapbox opens it, and showed an empty New York under a
                // plate reading 287 stays. The list says the same thing and says it truthfully,
                // so it is what gets drawn; the view switch still works and still says Map.
                final mappable = _mapView && shown.any((h) => h.latitude != null && h.longitude != null);

                // The Tip waits for stays to actually be there: one over a spinner, describing
                // cards that have not arrived, teaches nothing. See #62 and ADR-0006.
                return TipScope(
                    tip: tipFor(t, TipAnchors.hotelResult),
                    ready: !waitingForPrices && shown.isNotEmpty,
                    child: Stack(
                    children: [
                        if (!waitingForPrices && shown.isNotEmpty) Positioned.fill(
                            child: mappable
                                ? StayMap(
                                    hotels: shown,
                                    selectedId: _selectedId,
                                    currency: currency,
                                    card: _card,
                                    onSelect: _select,
                                    onOpen: _openStay,
                                    onMapTap: _dismiss,
                                    // What the search bar covers, so the map can ease a card
                                    // out from under it rather than drawing it there.
                                    topInset: MediaQuery.paddingOf(context).top + 120,
                                )
                                : _StayList(
                                    currency: currency,
                                    hotels: shown,
                                    onView: _openStay,
                                    // V2 credits the Philippine area boundaries api-v2 places
                                    // stays with, as their licence asks, under PH results.
                                    creditPhAreas: tripSearchStore.destination?.countryCode.toUpperCase() == 'PH',
                                    // V2's "Picked for your trip", above the list, once the
                                    // stays are in: not while they stream, or every arriving
                                    // stay would ask again.
                                    recommendations: waitingForPrices || widget.hotelId != null ||
                                            state == StayAvailability.checking
                                        ? null
                                        : hotelSearchRequest(
                                            destination: s.destinationLabel,
                                            countryCode: s.destination?.countryCode,
                                            checkIn: s.checkIn,
                                            checkOut: s.checkOut,
                                            adults: s.adults,
                                            children: s.children,
                                            currency: currency,
                                            locale: Localizations.localeOf(context).languageCode,
                                            stays: [
                                                for (final h in _pricedStays)
                                                    if (_inDisplayCurrency(h, currency) case final price?)
                                                        (
                                                            id: h.id,
                                                            name: h.name,
                                                            price: price,
                                                            currency: currency,
                                                            stars: null,
                                                            rating: h.score > 0 ? h.score : null,
                                                            area: h.area,
                                                        ),
                                            ],
                                        ),
                                    onRecommendedStay: (id) => context.push('/hotel/${Uri.encodeComponent(id)}'),
                                ),
                        ),

                        // Looking, or asked and not told. Over everything, as V2 covers the
                        // results surface rather than tucking a spinner into a corner.
                        if (waitingForPrices)
                            Positioned.fill(
                                child: StayStatus(
                                    busy: true,
                                    // V2's own wording, which does not name the place; the
                                    // toolbar above already says where the search is for.
                                    title: t.landing_search_searchingStays,
                                    lines: [t.mobile_hotels_searchingPrices],
                                ),
                            )
                        // A search that could not be made and one that found nothing are
                        // different answers, and used to read identically (#73). "We couldn't
                        // find hotels" under a supplier outage tells someone the city is full
                        // when nobody ever asked it.
                        else if (_namedHotel?.maintenance == true)
                            Positioned.fill(child: StayStatus(title: t.hotels_maintenance_title, lines: const []))
                        else if (_failed || (partial && _pricedStays.isEmpty))
                            Positioned.fill(
                                child: StayStatus(
                                    title: t.errors_generic,
                                    lines: [t.mobile_hotels_partnersUnreachable],
                                    actionLabel: t.auth_tryAgain,
                                    action: () => setState(() => _fetchIfNeeded(force: true)),
                                ),
                            )
                        else if (shown.isEmpty)
                            Positioned.fill(
                                child: StayStatus(
                                    title: t.search_v2_noAccommodations,
                                    lines: [
                                        if (widget.hotelId != null && _pricedStays.isEmpty) t.property_rooms_noRooms
                                        else t.mobile_hotels_noneFoundIn(widget.hotelName ?? s.destinationLabel),
                                        t.hotels_results_noMatchHint,
                                    ],
                                    // V2 offers to clear the filters when they are what emptied
                                    // the list; otherwise the way out is a new search.
                                    actionLabel: _filters.narrowedWithin(_priceFloor, _priceCeiling)
                                        ? t.hotels_filters_clear
                                        : t.search_results_whereTo,
                                    action: _filters.narrowedWithin(_priceFloor, _priceCeiling)
                                        ? () => setState(() => _filters = StayFilters(sort: _filters.sort, nearby: _filters.nearby))
                                        : () => context.go('/'),
                                ),
                            ),

                        Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: SafeArea(
                                bottom: false,
                                child: StayTopBar(
                                    query: widget.hotelName ?? _namedHotel?.name ?? s.destinationLabel,
                                    // V2's StayEditor label: the nights and who is coming, as
                                    // one control for the two questions the landing asked.
                                    dateLabel: '${formatDateRange(s.checkIn, s.checkOut)}'
                                        ' · ${t.property_bookingWidget_guests(s.adults)}',
                                    mapView: _mapView,
                                    showBack: widget.showBack,
                                    filtersActive: _filters.nearby || _filters.narrowedWithin(_priceFloor, _priceCeiling),
                                    onBack: () => context.canPop() ? context.pop() : context.go('/'),
                                    onEditSearch: () => context.go('/'),
                                    onEditDates: () => context.go('/'),
                                    onFilters: _openFilters,
                                    onToggleTheme: () => uiSettingsStore.setThemeMode(
                                        Theme.of(context).brightness == Brightness.dark
                                            ? ThemeMode.light
                                            : ThemeMode.dark,
                                    ),
                                    onToggleView: () => setState(() => _mapView = !_mapView),
                                ),
                            ),
                        ),

                        // How many stays the map is showing. Was the rail's header; now its own
                        // plate, bottom left, where V2 puts it too — the rail itself is gone
                        // and the one card left is drawn by the map. See ADR-0008.
                        //
                        // It also carries this screen's Tip. The Tip used to point at the
                        // rail's first card, which left it pointing at nothing once the rail
                        // went, and a painted card cannot hold it either. This plate is on the
                        // screen whether or not a card is open. See ADR-0006.
                        if (notice != null && !waitingForPrices && _pricedStays.isNotEmpty)
                            Positioned(left: mapGutter, right: mapGutter, bottom: mapGutter,
                                child: Material(color: StaySkin.of(context).surface, borderRadius: BorderRadius.circular(14),
                                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                        child: Row(children: [Expanded(child: Text(notice)),
                                            TextButton(onPressed: () => setState(() => _fetchIfNeeded(force: true)),
                                                child: Text(t.auth_tryAgain)),
                                        ])))),
                        if (mappable && !waitingForPrices && notice == null)
                            Positioned(
                                left: mapGutter,
                                bottom: mapGutter,
                                child: TipAnchor(
                                    id: TipAnchors.hotelResult,
                                    child: _Pill(
                                        skin: StaySkin.of(context),
                                        child: Text(
                                            t.search_v2_staysCount(shown.length),
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: StaySkin.of(context).title,
                                            ),
                                        ),
                                    ),
                                ),
                            ),
                    ],
                ),
                );
            },
        );
    }

    /// The property page is `/hotel/:id` — singular, as every other caller has it. Pushing
    /// `/hotels/<id>` landed on the router's not-found page, and nothing caught it because
    /// no test followed a result card through to the property.
    void _openStay(Hotel hotel) => context.push('/hotel/${Uri.encodeComponent(hotel.id)}');

    /// A stay's nightly price in the currency on show, or null while it cannot be: own prices
    /// go to the recommender only in the trip's currency, as V2 sends them.
    num? _inDisplayCurrency(Hotel h, String currency) {
        final shown = exchangeRates.convertForDisplay(h.fromRate, h.currency, currency);
        return shown.currency == currency.toUpperCase() ? shown.amount : null;
    }
}

/// The count, the handle that puts the cards away, and the cards themselves.
class _StayList extends StatelessWidget {
    const _StayList({
        required this.hotels,
        required this.currency,
        required this.onView,
        this.creditPhAreas = false,
        this.recommendations,
        this.onRecommendedStay,
    });

    final List<Hotel> hotels;
    final String currency;
    final ValueChanged<Hotel> onView;
    final bool creditPhAreas;
    final Map<String, dynamic>? recommendations;
    final ValueChanged<String>? onRecommendedStay;

    @override
    Widget build(BuildContext context) {
        return ColoredBox(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF0B1222)
                : const Color(0xFFF1F5F9),
            child: ListView.separated(
                // Clear of the toolbar floating above it.
                padding: const EdgeInsets.fromLTRB(16, 150, 16, 24),
                itemCount: 1 + hotels.length + (creditPhAreas && hotels.isNotEmpty ? 1 : 0),
                separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 0 : 12),
                itemBuilder: (context, index) {
                    if (index == 0) {
                        return RecommendationsStrip(
                            request: recommendations,
                            onHotel: onRecommendedStay,
                            padding: const EdgeInsets.only(bottom: 16),
                        );
                    }
                    final i = index - 1;
                    if (i == hotels.length) return const PhAreasCredit();
                    final card = StayListCard(
                        hotel: hotels[i],
                        currency: currency,
                        onOpen: () => onView(hotels[i]),
                    );
                    // The first card is what the Tip points at — the one a newcomer reads to
                    // learn what a price on this screen means. See #62.
                    return i == 0
                        ? TipAnchor(id: TipAnchors.hotelResult, child: card)
                        : card;
                },
            ),
        );
    }
}

/// The small rounded plate the stay count sits on, over the map.
///
/// It used to be part of the rail's header, which is why removing the rail took the count
/// with it — the client asked for the strip of cards gone, not for the screen to stop saying
/// how many stays it found. Now placed on its own, where V2 also has it.
class _Pill extends StatelessWidget {
    const _Pill({required this.child, required this.skin});

    final Widget child;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: skin.surface,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 12, offset: Offset(0, 3))],
        ),
        child: child,
    );
}
