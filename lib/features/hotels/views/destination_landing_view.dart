import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/shared/search/popular_destinations.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';

/// V2's `/destinations/:slug`: stays in that place, from the next Friday to the Sunday, for
/// two adults, as V2's destination page searches them.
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
            final place = destinationForSlug(widget.slug);
            if (place == null) return context.go('/');
            final (checkIn, checkOut) = defaultStay();
            tripSearchStore
                ..setDestination(place)
                ..setDates(checkIn, checkOut)
                ..setAdults(2)
                ..setChildren(0);
            context.go('/hotels');
        });
    }

    @override
    Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
