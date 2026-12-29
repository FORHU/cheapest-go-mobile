import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/search/popular_airports.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';

/// An airport's lounges, asked for on their own: which airport, flying out of it or just landed,
/// and how many people. On the home page's Lounges tab, and behind the bar on the lounges page.
///
/// [onDark] draws it for the home page's photograph; otherwise it takes the app's colours.
class LoungeSearchForm extends StatefulWidget {
    const LoungeSearchForm({
        required this.onSearch,
        this.airport,
        this.airportName,
        this.landing = false,
        this.people = 1,
        this.onDark = false,
        super.key,
    });

    final void Function({required String airport, required bool landing, required int people}) onSearch;
    final String? airport;

    /// "Seoul (ICN)", where the page already knows it.
    final String? airportName;
    final bool landing;
    final int people;
    final bool onDark;

    @override
    State<LoungeSearchForm> createState() => _LoungeSearchFormState();
}

class _LoungeSearchFormState extends State<LoungeSearchForm> {
    late String? _airport = widget.airport;
    late String? _name = widget.airportName ?? widget.airport;
    late bool _landing = widget.landing;
    late int _people = widget.people;

    Future<void> _pickAirport() async {
        final picked = await showLoungeAirports(context);
        if (picked == null || !mounted) return;
        setState(() {
            _airport = picked.iata;
            _name = loungeAirportName(picked);
        });
    }

    /// Asks for the airport first when there is none: a button that does nothing says nothing.
    Future<void> _submit() async {
        if (_airport == null) await _pickAirport();
        final airport = _airport;
        if (airport == null || !mounted) return;
        widget.onSearch(airport: airport, landing: _landing, people: _people);
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final title = widget.onDark ? Colors.white : c.textPrimary;
        final muted = widget.onDark ? Colors.white70 : c.textMuted;
        final field = BoxDecoration(
            color: widget.onDark ? const Color(0x730B1222) : c.surfaceMuted,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: widget.onDark ? const Color(0x26FFFFFF) : c.border),
        );
        final label = TextStyle(fontSize: 12, color: muted);
        final value = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: title);

        Widget way({required bool landing}) {
            final on = _landing == landing;
            return Expanded(
                child: Semantics(
                    button: true,
                    selected: on,
                    child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setState(() => _landing = landing),
                        child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                gradient: on ? kBrandGradient : null,
                                borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                                landing ? t.search_lounges_justLanded : t.search_lounges_flyingOut,
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: on ? Colors.white : muted,
                                ),
                            ),
                        ),
                    ),
                ),
            );
        }

        return Material(
            color: Colors.transparent,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    DecoratedBox(
                        decoration: field.copyWith(borderRadius: BorderRadius.circular(999)),
                        child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Row(children: [way(landing: false), way(landing: true)]),
                        ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                        _landing ? t.search_lounges_justLandedNote : t.search_lounges_flyingOutNote,
                        textAlign: TextAlign.center,
                        style: label,
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _pickAirport,
                        child: Ink(
                            decoration: field,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                                children: [
                                    Icon(
                                        _landing ? LucideIcons.planeLanding : LucideIcons.planeTakeoff,
                                        size: 18,
                                        color: muted,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                                Text(t.search_lounges_airport, style: label),
                                                Text(
                                                    _name ?? t.flights_lounges_page_pickAirport,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: value,
                                                ),
                                            ],
                                        ),
                                    ),
                                    Icon(LucideIcons.chevronRight, size: 18, color: muted),
                                ],
                            ),
                        ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                        decoration: field,
                        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                        child: Row(
                            children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(t.search_lounges_peopleLabel, style: value),
                                            Text(t.search_lounges_peopleNote, style: label),
                                        ],
                                    ),
                                ),
                                IconButton(
                                    tooltip: t.search_lounges_fewer,
                                    onPressed: _people > 1 ? () => setState(() => _people--) : null,
                                    icon: const Icon(LucideIcons.minus, size: 18),
                                    color: title,
                                    disabledColor: muted.withValues(alpha: 0.4),
                                ),
                                SizedBox(
                                    width: 24,
                                    child: Text('$_people', textAlign: TextAlign.center, style: value),
                                ),
                                IconButton(
                                    tooltip: t.search_lounges_more,
                                    onPressed: _people < maxLoungePeople ? () => setState(() => _people++) : null,
                                    icon: const Icon(LucideIcons.plus, size: 18),
                                    color: title,
                                    disabledColor: muted.withValues(alpha: 0.4),
                                ),
                            ],
                        ),
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _submit,
                        child: Ink(
                            height: 48,
                            decoration: BoxDecoration(
                                gradient: kBrandGradient,
                                borderRadius: BorderRadius.circular(999),
                            ),
                            child: Center(
                                child: Text(
                                    t.landing_search_submit,
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                    ),
                                ),
                            ),
                        ),
                    ),
                ],
            ),
        );
    }
}

/// "Seoul (ICN)".
String loungeAirportName(DestinationSuggestion airport) {
    final city = airport.city;
    return '${city == null || city.isEmpty ? airport.name : city} (${airport.iata})';
}

/// The airports to choose from: the popular ones until two letters are typed, then the index.
Future<DestinationSuggestion?> showLoungeAirports(BuildContext context) => showModalBottomSheet<DestinationSuggestion>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    builder: (_) => const _AirportSheet(),
);

class _AirportSheet extends StatefulWidget {
    const _AirportSheet();

    @override
    State<_AirportSheet> createState() => _AirportSheetState();
}

class _AirportSheetState extends State<_AirportSheet> {
    final _query = TextEditingController();
    Timer? _debounce;
    int _asked = 0;
    bool _loading = false;
    List<DestinationSuggestion> _found = const [];

    bool get _typed => _query.text.trim().length >= 2;

    @override
    void dispose() {
        _debounce?.cancel();
        _query.dispose();
        super.dispose();
    }

    void _onChanged(String _) {
        _debounce?.cancel();
        final ask = ++_asked;
        setState(() {
            _loading = _typed;
            if (!_typed) _found = const [];
        });
        if (!_typed) return;
        _debounce = Timer(const Duration(milliseconds: 200), () async {
            final found = await destinationsApi.search(_query.text, forFlights: true);
            if (!mounted || ask != _asked) return;
            setState(() {
                _loading = false;
                // Null is a lookup that failed, not an answer: what is listed stays.
                if (found != null) _found = found.where((a) => a.iata != null).toList();
            });
        });
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final options = _typed ? _found : kPopularAirports;
        return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.7,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: TextField(
                                controller: _query,
                                autofocus: true,
                                onChanged: _onChanged,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (_) {
                                    if (_typed && options.isNotEmpty) Navigator.pop(context, options.first);
                                },
                                decoration: InputDecoration(
                                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                                    hintText: t.landing_search_placeholder_airport,
                                    suffixIcon: _loading
                                        ? const Padding(
                                            padding: EdgeInsets.all(14),
                                            child: SizedBox.square(
                                                dimension: 16,
                                                child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                        )
                                        : null,
                                ),
                            ),
                        ),
                        Expanded(
                            child: ListView(
                                children: [
                                    if (_typed && !_loading && options.isEmpty)
                                        Padding(
                                            padding: const EdgeInsets.all(20),
                                            child: Text(
                                                t.search_noAirportsMatch(_query.text.trim()),
                                                style: TextStyle(color: c.textMuted),
                                            ),
                                        ),
                                    for (final airport in options)
                                        ListTile(
                                            onTap: () => Navigator.pop(context, airport),
                                            title: Text(
                                                loungeAirportName(airport),
                                                style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                            subtitle: Text(airport.name, style: TextStyle(color: c.textMuted)),
                                        ),
                                ],
                            ),
                        ),
                    ],
                ),
            ),
        );
    }
}
