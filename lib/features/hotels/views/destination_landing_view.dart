import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';

/// "bali-indonesia" → "Bali Indonesia", as V2's `slugToDestination` names the search.
String destinationFromSlug(String slug) => slug
    .split('-')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// V2's `/destinations/:slug`: stays in that place, for tomorrow to three nights later, for two
/// adults, as V2's destination page searches them.
///
/// The app already has the page that shows that search, so this sets the search up and opens
/// it, rather than drawing a second copy of the results.
class DestinationLandingView extends StatefulWidget {
    const DestinationLandingView({required this.slug, super.key});

    final String slug;

    @override
    State<DestinationLandingView> createState() => _DestinationLandingViewState();
}

class _DestinationLandingViewState extends State<DestinationLandingView> {
    @override
    void initState() {
        super.initState();
        // After the frame: the store notifies the screens listening to it, which may not
        // happen while the router is still building this one.
        WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final place = destinationFromSlug(widget.slug);
            if (place.isEmpty) return context.go('/');
            final today = DateUtils.dateOnly(DateTime.now());
            tripSearchStore
                ..setDestination(DestinationSuggestion(id: place, kind: DestinationKind.city, name: place))
                ..setDates(today.add(const Duration(days: 1)), today.add(const Duration(days: 4)))
                ..setAdults(2)
                ..setChildren(0);
            context.go('/hotels');
        });
    }

    @override
    Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
