import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/skeleton.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_search.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_widgets.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';
import 'package:cheapest_go_mobile/shared/stores/ui_store.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// `/lounges`: one airport's lounges, and its spas, sleep pods, dining and activities, to sort,
/// filter and pick from. V2's `lounges-view.tsx` at its phone size.
///
/// Two ways in ([LoungesPage]): a flight card's "Compare lounges", for the airport that flight
/// leaves from, and the Lounges tab's own search. Nothing is bought here: picking a lounge puts it
/// in the bar at the foot, and Continue opens it on LoungePair.
class LoungesView extends StatefulWidget {
    const LoungesView({required this.params, super.key});

    /// The route's query, V2's names.
    final Map<String, String> params;

    @override
    State<LoungesView> createState() => _LoungesViewState();
}

class _LoungesViewState extends State<LoungesView> {
    final _answer = GlobalKey<LoungesBuilderState>();

    LoungesPage get _page => LoungesPage.fromParams(widget.params);

    void _back() => context.canPop() ? context.pop() : context.go('/');

    Future<void> _change(LoungesPage page, String? airportName) async {
        final next = await showModalBottomSheet<String>(
            context: context,
            useRootNavigator: true,
            isScrollControlled: true,
            backgroundColor: context.colors.surface,
            builder: (sheet) => SafeArea(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                    child: LoungeSearchForm(
                        airport: page.airport,
                        airportName: airportName,
                        landing: page.landing,
                        people: page.people.clamp(1, maxLoungePeople),
                        onSearch: ({required airport, required landing, required people}) => Navigator.pop(
                            sheet,
                            loungeSearchPath(airport: airport, landing: landing, people: people),
                        ),
                    ),
                ),
            ),
        );
        // In place of this one, so back still leads to the flights or the home page.
        if (next != null && mounted) context.pushReplacement(next);
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final page = _page;
        return Scaffold(
            backgroundColor: context.colors.background,
            body: SafeArea(
                bottom: false,
                child: LoungesBuilder(
                    key: _answer,
                    asked: page.asked,
                    builder: (context, state) {
                        final at = state is LoungesReady ? state.airports.first : null;
                        final airport = at?.label ?? page.airport;
                        return Column(
                            children: [
                                _bar(t, page, airport),
                                Expanded(
                                    child: at != null
                                        ? _Lounges(
                                            // Started over at another airport; kept when only the people change.
                                            key: ValueKey('${page.airport}-${page.landing}'),
                                            at: at,
                                            page: page,
                                            heading: _heading(t, page, airport, hasOtherKinds(at.lounges)),
                                        )
                                        : ListView(
                                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                                            children: [
                                                _heading(t, page, airport, false),
                                                const SizedBox(height: 16),
                                                if (page.airport == null)
                                                    _Notice(
                                                        icon: LucideIcons.mapPin,
                                                        body: t.flights_lounges_page_pickBody,
                                                        action: (t.flights_lounges_page_pickAirport, () => _change(page, null)),
                                                    )
                                                else if (state is LoungesLoading)
                                                    const _Loading()
                                                else
                                                    _Notice(
                                                        icon: LucideIcons.sofa,
                                                        title: t.flights_lounges_page_noneTitle,
                                                        body: page.fromFlight
                                                            ? t.flights_lounges_page_noneBody
                                                            : t.flights_lounges_page_noneBodySearch,
                                                        action: (
                                                            t.flights_results_tryAgain,
                                                            () => _answer.currentState?.retry(),
                                                        ),
                                                        secondary: page.fromFlight
                                                            ? (t.flights_lounges_page_backToFlights, _back)
                                                            : (
                                                                t.flights_lounges_page_changeAirport,
                                                                () => _change(page, null),
                                                            ),
                                                    ),
                                            ],
                                        ),
                                ),
                            ],
                        );
                    },
                ),
            ),
        );
    }

    /// Back, and the search as one control that opens it to be changed.
    Widget _bar(AppLocalizations t, LoungesPage page, String? airport) {
        final c = context.colors;
        final people = t.search_lounges_people(page.people).replaceAll('#', '${page.people}');
        return Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
            child: Row(
                children: [
                    IconButton(
                        tooltip: page.fromFlight ? t.flights_lounges_page_backToFlights : t.common_goBack,
                        onPressed: _back,
                        icon: Icon(LucideIcons.arrowLeft, size: 20, color: c.textPrimary),
                    ),
                    Expanded(
                        child: Semantics(
                            button: true,
                            label: t.flights_lounges_page_searchBar,
                            child: Material(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(999),
                                child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () => _change(page, airport),
                                    child: Container(
                                        height: 48,
                                        padding: const EdgeInsets.symmetric(horizontal: 18),
                                        decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(color: c.border),
                                        ),
                                        child: Row(
                                            children: [
                                                Expanded(
                                                    child: Text(
                                                        airport ?? t.flights_lounges_page_pickAirport,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight: FontWeight.w600,
                                                            color: c.textPrimary,
                                                        ),
                                                    ),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(people, style: TextStyle(fontSize: 13, color: c.textMuted)),
                                            ],
                                        ),
                                    ),
                                ),
                            ),
                        ),
                    ),
                ],
            ),
        );
    }

    Widget _heading(AppLocalizations t, LoungesPage page, String? airport, bool more) {
        final c = context.colors;
        final day = page.date == null
            ? null
            : DateFormat.MMMEd(Localizations.localeOf(context).toString()).format(page.date!);
        final line = page.fromFlight
            ? [
                if (day != null) page.home ? t.flights_lounges_page_homeOn(day) : t.flights_lounges_page_outOn(day),
                t.flights_lounges_page_travellers(page.travellers).replaceAll('#', '${page.travellers}'),
            ]
            : [
                page.landing ? t.search_lounges_justLanded : t.search_lounges_flyingOut,
                t.search_lounges_people(page.people).replaceAll('#', '${page.people}'),
            ];
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(
                    airport == null
                        ? t.flights_lounges_title
                        : more
                        ? t.flights_lounges_page_titleInShortMore(airport)
                        : t.flights_lounges_page_titleInShort(airport),
                    style: TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
                if (airport != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(line.join(' · '), style: TextStyle(fontSize: 13, color: c.textMuted)),
                    ),
            ],
        );
    }
}

/// The filters, the cards they leave, and the bar with the one picked.
class _Lounges extends StatefulWidget {
    const _Lounges({required this.at, required this.page, required this.heading, super.key});

    final AirportLounges at;
    final LoungesPage page;
    final Widget heading;

    @override
    State<_Lounges> createState() => _LoungesState();
}

class _LoungesState extends State<_Lounges> {
    LoungeSort _sort = LoungeSort.price;
    final _kinds = <LoungeKind>{};
    final _terminals = <String>{};

    /// With its currency: a limit set in dollars means nothing once the page prints won.
    ({double amount, String currency})? _limit;
    String? _pickedId;
    bool _filtersOpen = false;

    void _clear() => setState(() {
        _kinds.clear();
        _terminals.clear();
        _limit = null;
    });

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final lounges = <ShownLounge>[
            for (final l in widget.at.lounges) (lounge: l, amount: shownLoungePrice(l)?.amount),
        ];
        final currency = widget.at.lounges.map(shownLoungePrice).nonNulls.firstOrNull?.currency ??
            uiSettingsStore.displayCurrency;
        final scale = loungePriceScale(lounges);
        final upTo = _limit?.currency == currency ? _limit?.amount : null;
        final found = arrangeLounges(lounges, sort: _sort, kinds: _kinds, terminals: _terminals, upTo: upTo);

        // The cheapest of those left, whatever order they are shown in.
        final lead = lounges.where((l) => l.amount != null && found.contains(l)).firstOrNull;
        final rest = found.where((l) => l != lead).toList();
        // What was picked stays picked behind a filter; until something is, the airport's cheapest.
        final picked = lounges.firstWhere((l) => l.lounge.id == _pickedId, orElse: () => lounges.first);
        final tip = widget.page.landing
            ? t.flights_lounges_page_terminalTipLanded
            : t.flights_lounges_page_terminalTip;

        Widget card(ShownLounge l, {String? label}) => _LoungeCard(
            lounge: l.lounge,
            picked: l == picked,
            label: label,
            // A search of its own may turn up lounges only one kind of flight reaches. Asked with a
            // flight, api-v2 has left those out.
            showFlightKind: !widget.page.fromFlight,
            onPick: () => setState(() => _pickedId = l.lounge.id),
        );

        final muted = TextStyle(fontSize: 13, height: 1.4, color: c.textMuted);
        return Stack(
            children: [
                ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
                    children: [
                        widget.heading,
                        const SizedBox(height: 14),
                        ..._filters(t, lounges, scale, upTo, currency),
                        Text(
                            (hasOtherKinds(widget.at.lounges)
                                    ? t.flights_lounges_page_foundMore(found.length)
                                    : t.flights_lounges_page_found(found.length))
                                .replaceAll('#', '${found.length}'),
                            style: muted,
                        ),
                        Text(t.flights_lounges_disclaimer(loungePartnerName), style: muted),
                        Text(tip, style: muted),
                        const SizedBox(height: 14),
                        if (found.isEmpty)
                            _Notice(
                                title: t.flights_lounges_page_noMatch,
                                secondary: (t.flights_results_clearFilters, _clear),
                            )
                        else ...[
                            if (lead != null) ...[
                                card(
                                    lead,
                                    label: _terminals.isNotEmpty && lead.lounge.terminal != null
                                        ? t.flights_lounges_page_leadTerminal(lead.lounge.terminal!)
                                        : t.flights_lounges_page_leadAirport,
                                ),
                                const SizedBox(height: 12),
                            ],
                            LoungePairs(children: [for (final l in rest) card(l)]),
                        ],
                    ],
                ),
                Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
                    child: _PickedBar(lounge: picked.lounge, people: widget.page.people),
                ),
            ],
        );
    }

    List<Widget> _filters(
        AppLocalizations t,
        List<ShownLounge> lounges,
        ({double low, double high})? scale,
        double? upTo,
        String currency,
    ) {
        final c = context.colors;
        final kinds = loungeKinds(lounges);
        final terminals = loungeTerminals(lounges);
        if (kinds.length < 2 && terminals.length < 2 && scale == null) return const [];

        Widget chip(String label, bool on, VoidCallback onTap, {IconData? icon}) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
                button: true,
                selected: on,
                child: Material(
                    color: on ? null : c.surface,
                    borderRadius: BorderRadius.circular(999),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                        decoration: on ? const BoxDecoration(gradient: kBrandGradient) : null,
                        child: InkWell(
                            onTap: onTap,
                            child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    border: on ? null : Border.all(color: c.border),
                                ),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        if (icon != null) ...[
                                            Icon(icon, size: 16, color: c.textPrimary),
                                            const SizedBox(width: 8),
                                        ],
                                        Text(
                                            label,
                                            style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: on ? Colors.white : c.textSecondary,
                                            ),
                                        ),
                                    ],
                                ),
                            ),
                        ),
                    ),
                ),
            ),
        );

        void toggle<T>(Set<T> set, T value) =>
            setState(() => set.contains(value) ? set.remove(value) : set.add(value));

        return [
            SizedBox(
                height: 40,
                child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                        if (terminals.length > 1 || scale != null)
                            chip(
                                t.flights_results_filters,
                                false,
                                () => setState(() => _filtersOpen = !_filtersOpen),
                                icon: LucideIcons.slidersHorizontal,
                            ),
                        if (kinds.length > 1)
                            for (final kind in kinds)
                                chip(loungeKindLabel(t, kind), _kinds.contains(kind), () => toggle(_kinds, kind)),
                        if (terminals.length > 1)
                            for (final terminal in terminals)
                                chip(terminal, _terminals.contains(terminal), () => toggle(_terminals, terminal)),
                    ],
                ),
            ),
            if (_filtersOpen) ...[
                const SizedBox(height: 12),
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            if (terminals.length > 1)
                                Wrap(
                                    runSpacing: 8,
                                    children: [
                                        for (final (sort, label) in [
                                            (LoungeSort.price, t.flights_lounges_page_cheapest),
                                            (LoungeSort.terminal, t.flights_lounges_page_byTerminal),
                                        ])
                                            chip(label, _sort == sort, () => setState(() => _sort = sort)),
                                    ],
                                ),
                            if (scale != null) ...[
                                if (terminals.length > 1) const SizedBox(height: 14),
                                Row(
                                    children: [
                                        Expanded(
                                            child: Text(
                                                t.flights_lounges_page_upToEach,
                                                style: TextStyle(fontSize: 14, color: c.textSecondary),
                                            ),
                                        ),
                                        Text(
                                            formatMoney((upTo ?? scale.high).round(), currency),
                                            style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: c.textPrimary,
                                            ),
                                        ),
                                    ],
                                ),
                                Slider(
                                    min: scale.low,
                                    max: scale.high,
                                    value: (upTo ?? scale.high).clamp(scale.low, scale.high),
                                    semanticFormatterCallback: (v) => formatMoney(v.round(), currency),
                                    onChanged: (v) => setState(
                                        () => _limit = v >= scale.high ? null : (amount: v, currency: currency),
                                    ),
                                ),
                            ],
                        ],
                    ),
                ),
            ],
            const SizedBox(height: 14),
        ];
    }
}

/// One offer, the whole card picking it. With a [label] it is the cheapest, across the top.
class _LoungeCard extends StatelessWidget {
    const _LoungeCard({
        required this.lounge,
        required this.picked,
        required this.showFlightKind,
        required this.onPick,
        this.label,
    });

    final Lounge lounge;
    final bool picked;
    final bool showFlightKind;
    final VoidCallback onPick;
    final String? label;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final skin = LoungeSkin.of(context);
        final lead = label != null;
        final price = loungePriceText(lounge);
        // How to get to it: LoungePair's words up to the dot. The rest is the kind of flight.
        final access = lead ? lounge.location?.split(' · ').first : null;
        final kind = !showFlightKind
            ? null
            : switch (lounge.serves) {
                LoungeServes.international => t.flights_lounges_serves_international,
                LoungeServes.domestic => t.flights_lounges_serves_domestic,
                null => null,
            };
        final small = TextStyle(fontSize: 13, height: 1.35, color: c.textMuted);
        return Semantics(
            button: true,
            selected: picked,
            child: Material(
                color: c.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: picked
                        ? BorderSide(color: skin.link, width: 2)
                        : BorderSide(color: c.border),
                ),
                child: InkWell(
                    onTap: onPick,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            SizedBox(height: lead ? 180 : 100, child: LoungePhoto(lounge)),
                            Padding(
                                padding: EdgeInsets.fromLTRB(lead ? 16 : 12, 12, lead ? 16 : 12, 14),
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        if (lead)
                                            Text(
                                                label!,
                                                style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: skin.link,
                                                ),
                                            ),
                                        Text(
                                            lounge.name,
                                            style: TextStyle(
                                                fontSize: lead ? 20 : 14,
                                                height: 1.3,
                                                fontWeight: FontWeight.w700,
                                                color: c.textPrimary,
                                            ),
                                        ),
                                        if (lounge.terminal != null) Text(lounge.terminal!, style: small),
                                        if (access != null) Text(access, style: small),
                                        if (kind != null)
                                            Text(kind, style: small.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
                                        if (price != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                                t.flights_lounges_fromPrice(price),
                                                style: TextStyle(
                                                    fontSize: lead ? 24 : 17,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.textPrimary,
                                                ),
                                            ),
                                        ],
                                    ],
                                ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

/// The lounge picked, what it comes to for the adults, and the way on to LoungePair.
class _PickedBar extends StatelessWidget {
    const _PickedBar({required this.lounge, required this.people});

    final Lounge lounge;
    final int people;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final total = loungePriceText(lounge, people: people);
        final small = TextStyle(fontSize: 13, height: 1.3, color: c.textSecondary);
        return Semantics(
            container: true,
            label: t.flights_lounges_page_selected,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    color: c.surfaceElevated,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.border),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8))],
                ),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Row(
                        children: [
                            Expanded(
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        if (total != null)
                                            Text(
                                                t.flights_lounges_fromPrice(total),
                                                style: TextStyle(
                                                    fontSize: 18,
                                                    height: 1.25,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.textPrimary,
                                                ),
                                            ),
                                        Text(lounge.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                                        Text(
                                            t.flights_lounges_page_passes(people).replaceAll('#', '$people'),
                                            style: small,
                                        ),
                                    ],
                                ),
                            ),
                            const SizedBox(width: 12),
                            Semantics(
                                button: true,
                                label: t.flights_lounges_page_continueOn(loungePartnerName),
                                excludeSemantics: true,
                                onTap: () => openLounge(context, lounge),
                                child: Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                    clipBehavior: Clip.antiAlias,
                                    child: Ink(
                                        height: 46,
                                        decoration: const BoxDecoration(gradient: kBrandGradient),
                                        child: InkWell(
                                            onTap: () => openLounge(context, lounge),
                                            child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                                child: Row(
                                                    children: [
                                                        Text(
                                                            t.flights_lounges_page_continue,
                                                            style: const TextStyle(
                                                                fontSize: 14,
                                                                fontWeight: FontWeight.w600,
                                                                color: Colors.white,
                                                            ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        const Icon(
                                                            LucideIcons.externalLink,
                                                            size: 16,
                                                            color: Colors.white,
                                                        ),
                                                    ],
                                                ),
                                            ),
                                        ),
                                    ),
                                ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

/// Why there is nothing to show, and what to do next.
class _Notice extends StatelessWidget {
    const _Notice({this.icon, this.title, this.body, this.action, this.secondary});

    final IconData? icon;
    final String? title;
    final String? body;
    final (String, VoidCallback)? action;
    final (String, VoidCallback)? secondary;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(20)),
            child: Column(
                children: [
                    if (icon != null) ...[
                        CircleAvatar(
                            radius: 30,
                            backgroundColor: dark ? Colors.white : TwPalette.slate900,
                            child: Icon(icon, size: 24, color: dark ? TwPalette.slate900 : Colors.white),
                        ),
                        const SizedBox(height: 18),
                    ],
                    if (title != null)
                        Text(
                            title!,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.textPrimary),
                        ),
                    if (body != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                                body!,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14, height: 1.45, color: c.textMuted),
                            ),
                        ),
                    if (action != null) ...[
                        const SizedBox(height: 22),
                        FilledButton(onPressed: action!.$2, child: Text(action!.$1)),
                    ],
                    if (secondary != null) TextButton(onPressed: secondary!.$2, child: Text(secondary!.$1)),
                ],
            ),
        );
    }
}

/// The page's shape while the lounges are looked up.
class _Loading extends StatelessWidget {
    const _Loading();

    @override
    Widget build(BuildContext context) => Semantics(
        label: AppLocalizations.of(context)!.search_lounges_searching,
        child: const Column(
            children: [
                Skeleton(height: 290, borderRadius: 16),
                SizedBox(height: 12),
                Row(
                    children: [
                        Expanded(child: Skeleton(height: 200, borderRadius: 16)),
                        SizedBox(width: 12),
                        Expanded(child: Skeleton(height: 200, borderRadius: 16)),
                    ],
                ),
            ],
        ),
    );
}
