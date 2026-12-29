import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:cheapest_go_mobile/features/flights/components/flight_chrome.dart';
import 'package:cheapest_go_mobile/features/flights/lib/flight_utils.dart';
import 'package:cheapest_go_mobile/features/flights/models/flight_fare.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/airline_badge.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';

/// The outbound already chosen, above the returns sold with it, and the way to change it.
/// V2's `chosen-outbound.tsx`.
class ChosenOutbound extends StatelessWidget {
  const ChosenOutbound({required this.offer, required this.onChange, super.key});

  /// The offer as its outbound alone (`offerLeg`).
  final FlightFare offer;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    if (offer.segments.isEmpty) return const SizedBox.shrink();
    final t = AppLocalizations.of(context)!;
    final skin = FlightSkin.of(context);
    final accent = skin == FlightSkin.dark ? TwPalette.blue400 : TwPalette.blue600;
    final first = offer.segments.first;
    final last = offer.segments.last;
    final days = dayOffset(first.departure?.time, last.arrival?.time);
    final airline = first.airlineName.isEmpty ? first.airline : first.airlineName;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: skin.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TwPalette.blue500.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          AirlineBadge(code: first.airline, name: airline, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.check, size: 13, color: accent),
                    const SizedBox(width: 4),
                    Text(
                      t.flights_itinerary_outbound,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: accent),
                    ),
                  ],
                ),
                Text(
                  '${first.origin} → ${last.destination} · '
                  '${formatTime(first.departure?.time)} – ${formatTime(last.arrival?.time)}${days > 0 ? ' +$days' : ''}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: skin.title),
                ),
                Text(
                  '$airline · ${offer.segments.map((s) => s.flightNumber).join(', ')} · '
                  '${formatDateTime(first.departure?.time, locale: Localizations.localeOf(context).toString())}',
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              foregroundColor: accent,
            ),
            child: Text(
              t.flights_roundTrip_change,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
