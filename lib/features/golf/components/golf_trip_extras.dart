import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/lib/countries.dart';
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/search/popular_airports.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';

/// "Philippines" → "PH"; null for a name we do not hold.
String? countryCodeOf(String country) {
    final name = country.trim().toLowerCase();
    for (final e in kCountriesByCode.entries) {
        if (e.value.toLowerCase() == name) return e.key;
    }
    return null;
}

/// Where to look for a hotel, nearest first: the course's town, then the larger areas its address
/// names after it. A course's own town often has no hotels we hold.
List<String> stayCandidates(String city, String? address) {
    final parts = (address ?? '').split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    final at = parts.indexWhere((p) => p.toLowerCase() == city.trim().toLowerCase());
    final seen = <String>{};
    return [city.trim(), ...parts.skip(at + 1 > 0 ? at + 1 : 1)]
        .where((p) => p.isNotEmpty && seen.add(p.toLowerCase()))
        .toList();
}

/// The rest of the trip around a round: a hotel near the course, from the night before to the day
/// after, and flights there for someone who would have to fly. Nothing is drawn for either until
/// there is somewhere to send them.
class GolfTripExtras extends StatefulWidget {
    const GolfTripExtras({
        required this.city,
        required this.country,
        required this.players,
        this.address,
        this.date,
        super.key,
    });

    final String city;
    final String country;
    final String? address;

    /// "YYYY-MM-DD", on the course's calendar.
    final String? date;
    final int players;

    @override
    State<GolfTripExtras> createState() => _GolfTripExtrasState();
}

class _GolfTripExtrasState extends State<GolfTripExtras> {
    String? _stay;
    DestinationSuggestion? _airport;
    late final _countryCode = countryCodeOf(widget.country);

    @override
    void initState() {
        super.initState();
        unawaited(_findStay());
        unawaited(_findAirport());
    }

    Future<void> _findStay() async {
        for (final place in stayCandidates(widget.city, widget.address)) {
            final hotels = await golfApi.hotelsIn(place, _countryCode);
            if (!mounted) return;
            if (hotels > 0) return setState(() => _stay = place);
        }
    }

    Future<void> _findAirport() async {
        final found = await destinationsApi.search(widget.city, forFlights: true);
        if (!mounted) return;
        // Only in the course's own country: there is more than one city of most names.
        final airport = (found ?? const <DestinationSuggestion>[])
            .where((a) => a.iata != null && _countryCode != null && a.countryCode.toUpperCase() == _countryCode)
            .firstOrNull;
        if (airport != null) setState(() => _airport = airport);
    }

    (DateTime, DateTime)? get _dates {
        final day = widget.date == null ? null : DateTime.tryParse(widget.date!);
        return day == null
            ? null
            : (DateTime(day.year, day.month, day.day - 1), DateTime(day.year, day.month, day.day + 1));
    }

    void _hotels() {
        tripSearchStore
            ..setDestination(DestinationSuggestion(
                id: _stay!, kind: DestinationKind.city, name: _stay!, countryCode: _countryCode ?? ''))
            ..setAdults(widget.players)
            ..setChildren(0);
        if (_dates case final d?) tripSearchStore.setDates(d.$1, d.$2);
        context.push('/hotels');
    }

    void _flights(DestinationSuggestion from) {
        final d = _dates;
        context.push(Uri(path: '/flights/search', queryParameters: {
            'origin': from.iata,
            'destination': _airport!.iata,
            if (d != null) ...{'depart': courseDateText(d.$1), 'return': courseDateText(d.$2)},
            'tripType': 'round-trip',
            'adults': '${widget.players}',
        }).toString());
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final home = homeAirportFor(Localizations.localeOf(context).languageCode);
        // Someone already in the country is not offered a flight to it.
        final airport = home.countryCode == _countryCode ? null : _airport;
        if (_stay == null && airport == null) return const SizedBox.shrink();
        final d = _dates;
        final dates = d == null ? null : formatDateRange(d.$1, d.$2);

        Widget card(IconData icon, String title, String line, String action, VoidCallback onTap) => Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
                color: c.surface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: c.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: onTap,
                    child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                            children: [
                                Icon(icon, color: c.accent),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(
                                                title,
                                                style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary),
                                            ),
                                            Text(line, style: TextStyle(fontSize: 13, color: c.textMuted)),
                                        ],
                                    ),
                                ),
                                const SizedBox(width: 8),
                                Text(action, style: TextStyle(fontWeight: FontWeight.w600, color: c.accent)),
                            ],
                        ),
                    ),
                ),
            ),
        );

        return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Text(
                        t.golf_trip_title,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary),
                    ),
                    if (_stay != null)
                        card(
                            Icons.hotel_rounded,
                            _stay == widget.city ? t.golf_trip_hotel(_stay!) : t.golf_trip_hotelNearby(_stay!),
                            dates == null ? t.golf_trip_hotelLine : t.golf_trip_hotelDates(dates),
                            t.golf_trip_hotelCta,
                            _hotels,
                        ),
                    if (airport != null)
                        card(
                            Icons.flight_takeoff_rounded,
                            t.golf_trip_flight(airport.iata!),
                            dates == null
                                ? t.golf_trip_flightLine(home.city!)
                                : t.golf_trip_flightDates(home.city!, dates),
                            t.golf_trip_flightCta,
                            () => _flights(home),
                        ),
                ],
            ),
        );
    }
}
