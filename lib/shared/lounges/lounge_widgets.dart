import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/flags/features.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';
import 'package:cheapest_go_mobile/shared/stores/ui_store.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// The colours lounges are drawn in on every screen: the flight card's own.
class LoungeSkin {
    const LoungeSkin._(this.surface, this.ticket, this.title, this.text, this.muted, this.hairline, this.link);

    final Color surface;

    /// A lounge's ticket, which sits on a flight card.
    final Color ticket;
    final Color title;
    final Color text;
    final Color muted;
    final Color hairline;
    final Color link;

    static const _light = LoungeSkin._(TwPalette.white, TwPalette.slate100, TwPalette.slate900, TwPalette.slate600,
        TwPalette.slate500, TwPalette.slate300, TwPalette.blue600);
    static const _dark = LoungeSkin._(TwPalette.slate900, TwPalette.slate800, TwPalette.slate50, TwPalette.slate300,
        TwPalette.slate400, Color(0x26FFFFFF), TwPalette.blue400);

    static LoungeSkin of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? _dark : _light;
}

/// A lounge's price as the pages print it: in the currency being read once the rates are live,
/// LoungePair's until then.
({num amount, String currency})? shownLoungePrice(Lounge lounge) {
    final price = lounge.price;
    return price == null
        ? null
        : exchangeRates.convertForDisplay(price.amount, price.currency, uiSettingsStore.displayCurrency);
}

/// In whole amounts.
String? loungePriceText(Lounge lounge, {int people = 1}) {
    final price = shownLoungePrice(lounge);
    return price == null ? null : formatMoney(price.amount * people, price.currency);
}

/// Opens an offer on LoungePair, in the browser, with the brand's tag that credits the visit.
Future<void> openLounge(BuildContext context, Lounge lounge) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = AppLocalizations.of(context)!.flights_referrals_redirect_invalid;
    final link = loungePairLink(lounge.url);
    var opened = false;
    try {
        opened = link != null && await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (_) {
        // Said below.
    }
    if (!opened) messenger?.showSnackBar(SnackBar(content: Text(failed)));
}

IconData loungeIcon(LoungeKind kind) => switch (kind) {
    LoungeKind.lounge => LucideIcons.sofa,
    LoungeKind.spa => LucideIcons.sparkles,
    LoungeKind.sleep => LucideIcons.bedDouble,
    LoungeKind.dining => LucideIcons.utensilsCrossed,
    LoungeKind.activity => LucideIcons.ticket,
};

String loungeKindLabel(AppLocalizations t, LoungeKind kind) => switch (kind) {
    LoungeKind.lounge => t.flights_lounges_kinds_lounge,
    LoungeKind.spa => t.flights_lounges_kinds_spa,
    LoungeKind.sleep => t.flights_lounges_kinds_sleep,
    LoungeKind.dining => t.flights_lounges_kinds_dining,
    LoungeKind.activity => t.flights_lounges_kinds_activity,
};

/// An offer's photo, or a quiet tile with its kind's icon when LoungePair has none.
class LoungePhoto extends StatelessWidget {
    const LoungePhoto(this.lounge, {super.key});

    final Lounge lounge;

    @override
    Widget build(BuildContext context) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final tile = DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [TwPalette.slate700, TwPalette.slate900]
                        : const [TwPalette.slate400, TwPalette.slate600],
                ),
            ),
            child: Center(child: Icon(loungeIcon(lounge.kind), size: 32, color: Colors.white54)),
        );
        final image = lounge.image;
        if (image == null) return tile;
        return Image(
            image: CachedNetworkImageProvider(image),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            excludeFromSemantics: true,
            loadingBuilder: (_, child, progress) => progress == null ? child : tile,
            errorBuilder: (_, _, _) => tile,
        );
    }
}

/// What a screen has been told about its airports' lounges.
sealed class LoungesState {
    const LoungesState();
}

class LoungesLoading extends LoungesState {
    const LoungesLoading();
}

class LoungesReady extends LoungesState {
    const LoungesReady(this.airports);

    /// Each with at least one offer.
    final List<AirportLounges> airports;
}

/// Not shown in this build, none there, or they could not be read.
class LoungesHidden extends LoungesState {
    const LoungesHidden();
}

/// Asks for lounges and draws what [builder] makes of the answer, asking again while it is on
/// screen so that no price is older than LoungePair allows.
class LoungesBuilder extends StatefulWidget {
    const LoungesBuilder({required this.asked, required this.builder, super.key});

    final LoungesAsked asked;
    final Widget Function(BuildContext context, LoungesState state) builder;

    @override
    State<LoungesBuilder> createState() => LoungesBuilderState();
}

class LoungesBuilderState extends State<LoungesBuilder> with WidgetsBindingObserver {
    LoungesState _state = const LoungesHidden();
    Timer? _timer;
    int _run = 0;

    bool get _enabled => loungesVisible && widget.asked.airports.isNotEmpty;

    @override
    void initState() {
        super.initState();
        WidgetsBinding.instance.addObserver(this);
        exchangeRates
            ..addListener(_redraw)
            ..refresh();
        _start();
    }

    @override
    void didUpdateWidget(LoungesBuilder oldWidget) {
        super.didUpdateWidget(oldWidget);
        if (oldWidget.asked.key != widget.asked.key) _start();
    }

    @override
    void dispose() {
        WidgetsBinding.instance.removeObserver(this);
        exchangeRates.removeListener(_redraw);
        _timer?.cancel();
        super.dispose();
    }

    /// Back from LoungePair, or from anywhere else: the prices may have gone stale meanwhile.
    @override
    void didChangeAppLifecycleState(AppLifecycleState state) {
        if (state == AppLifecycleState.resumed) unawaited(_ask());
    }

    void _redraw() {
        if (mounted) setState(() {});
    }

    void _start() {
        _timer?.cancel();
        _state = _enabled ? const LoungesLoading() : const LoungesHidden();
        if (!_enabled) return;
        _timer = Timer.periodic(LoungesApi.keep, (_) => unawaited(_ask()));
        unawaited(_ask());
    }

    /// Asks from the beginning, for a screen's "Try again".
    void retry() {
        setState(() => _state = const LoungesLoading());
        unawaited(_ask(again: true));
    }

    Future<void> _ask({bool again = false}) async {
        if (!_enabled) return;
        final run = ++_run;
        final found = await loungesApi.at(widget.asked, again: again);
        if (!mounted || run != _run) return;
        setState(() => _state = found == null || found.isEmpty ? const LoungesHidden() : LoungesReady(found));
    }

    @override
    Widget build(BuildContext context) => widget.builder(context, _state);
}

/// The lounges at the airports a booked trip leaves from, on the confirmation and on the trip's own
/// page: every kind LoungePair sells there, the traveller's own terminal first. Nothing is drawn
/// until there is something to show.
class BookedLounges extends StatelessWidget {
    const BookedLounges({required this.departures, required this.frame, super.key});

    /// The next two are asked about: both ends of a round trip.
    final List<BookedDeparture> departures;

    /// The screen's own panel, given the section's title and what goes in it.
    final Widget Function(BuildContext context, String title, Widget body) frame;

    @override
    Widget build(BuildContext context) {
        if (!loungesVisible) return const SizedBox.shrink();
        return _collect(context, departures.take(2).toList(), const []);
    }

    /// Asked a departure at a time, since which lounges a traveller can reach depends on the flight.
    Widget _collect(BuildContext context, List<BookedDeparture> left, List<(BookedDeparture, AirportLounges)> found) {
        if (left.isEmpty) return _section(context, found);
        final next = left.first;
        return LoungesBuilder(
            key: ValueKey('${next.airport}-${next.destination}'),
            asked: LoungesAsked([next.airport], origin: next.airport, destination: next.destination),
            builder: (context, state) => _collect(context, left.sublist(1), [
                ...found,
                if (state is LoungesReady) (next, state.airports.first),
            ]),
        );
    }

    Widget _section(BuildContext context, List<(BookedDeparture, AirportLounges)> found) {
        if (found.isEmpty) return const SizedBox.shrink();
        final t = AppLocalizations.of(context)!;
        final skin = LoungeSkin.of(context);
        final more = found.any((f) => hasOtherKinds(f.$2.lounges));
        return frame(
            context,
            more ? t.flights_lounges_titleMore : t.flights_lounges_title,
            Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Text(
                        t.flights_lounges_disclaimer(loungePartnerName),
                        style: TextStyle(fontSize: 13, height: 1.4, color: skin.muted),
                    ),
                    for (final (departure, at) in found) ...[
                        const SizedBox(height: 16),
                        AirportLoungeGrid(at: at, terminal: departure.terminal, home: departure.home),
                    ],
                ],
            ),
        );
    }
}

/// One airport's offers, a row of photo cards per kind, those in the traveller's terminal first.
class AirportLoungeGrid extends StatelessWidget {
    const AirportLoungeGrid({required this.at, this.terminal, this.home = false, super.key});

    final AirportLounges at;

    /// The airline's code for the terminal the flight leaves from.
    final String? terminal;
    final bool home;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final skin = LoungeSkin.of(context);
        final code = terminalCode(terminal);
        final near = code == null ? const <Lounge>[] : at.lounges.where((l) => isInTerminal(l.terminal, code)).toList();
        final cards = [...near, ...at.lounges.where((l) => !near.contains(l))];
        final kinds = LoungeKind.values.where((k) => cards.any((l) => l.kind == k)).toList();
        final terminalName = code == null ? null : t.flights_itinerary_terminal(code);

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                Text(
                    home ? t.flights_lounges_flyingHome(at.label) : t.flights_lounges_flyingOut(at.label),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: skin.title),
                ),
                if (terminalName != null) ...[
                    const SizedBox(height: 2),
                    Text(
                        near.isNotEmpty && near.length < cards.length
                            ? t.flights_lounges_leavesFromFirst(terminalName)
                            : t.flights_lounges_leavesFrom(terminalName),
                        style: TextStyle(fontSize: 13, color: skin.muted),
                    ),
                ],
                for (final kind in kinds) ...[
                    const SizedBox(height: 10),
                    if (kinds.length > 1) ...[
                        Text(
                            loungeKindLabel(t, kind).toUpperCase(),
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                                color: skin.muted,
                            ),
                        ),
                        const SizedBox(height: 6),
                    ],
                    LoungePairs(children: [
                        for (final lounge in cards.where((l) => l.kind == kind)) _PhotoCard(lounge: lounge),
                    ]),
                ],
            ],
        );
    }
}

/// Cards two to a row, each row as tall as its taller card.
class LoungePairs extends StatelessWidget {
    const LoungePairs({required this.children, super.key});

    final List<Widget> children;

    @override
    Widget build(BuildContext context) => Column(
        children: [
            for (var i = 0; i < children.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 12),
                IntrinsicHeight(
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            Expanded(child: children[i]),
                            const SizedBox(width: 12),
                            Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
                        ],
                    ),
                ),
            ],
        ],
    );
}

class _PhotoCard extends StatelessWidget {
    const _PhotoCard({required this.lounge});

    final Lounge lounge;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final price = loungePriceText(lounge);
        final spot = lounge.terminal ?? lounge.location;
        return Semantics(
            button: true,
            child: SizedBox(
                height: 156,
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                        fit: StackFit.expand,
                        children: [
                            LoungePhoto(lounge),
                            // Keeps the white words legible on any photo.
                            const DecoratedBox(
                                decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        begin: Alignment.center,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0x00000000), Color(0xC7000000)],
                                    ),
                                ),
                            ),
                            Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text(
                                            lounge.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                height: 1.2,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                            ),
                                        ),
                                        // A name may be cut short, a price never is.
                                        if (price != null)
                                            Text(
                                                t.flights_lounges_fromPrice(price),
                                                style: const TextStyle(
                                                    fontSize: 15,
                                                    height: 1.3,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                ),
                                            ),
                                        if (spot != null)
                                            Text(
                                                spot,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12, color: Color(0xD9FFFFFF)),
                                            ),
                                    ],
                                ),
                            ),
                            Material(
                                color: Colors.transparent,
                                child: InkWell(onTap: () => openLounge(context, lounge)),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}
