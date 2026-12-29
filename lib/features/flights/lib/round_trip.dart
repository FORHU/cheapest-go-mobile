import 'package:cheapest_go_mobile/features/flights/lib/filter_offers.dart';
import 'package:cheapest_go_mobile/features/flights/lib/flight_utils.dart';
import 'package:cheapest_go_mobile/features/flights/models/flight_fare.dart';

/// Choosing a round trip one flight at a time: V2's `round-trip.ts`.
///
/// The airline sells a round trip as one offer with both flights in it, so a search answers with
/// every pairing: one outbound comes back a dozen times over, once per return and per fare. The
/// results page asks for the outbound first, then lists the returns sold with it.
enum FlightLeg { outbound, inbound }

bool isRoundTripOffer(FlightFare offer) => groupSegmentsBySlice(offer.segments).length == 2;

/// The outbound's flights and when they leave: the same for every offer that shares it.
String outboundKey(FlightFare offer) {
  final slices = groupSegmentsBySlice(offer.segments);
  if (slices.isEmpty) return '';
  return slices.first.segments.map((s) => '${s.flightNumber}@${s.departure?.time ?? ''}').join('_');
}

/// A round-trip offer as one of its flights: that direction's segments, stops and time, at the
/// whole trip's price. The cards, filters and sorts then all speak of the flight being chosen.
/// For showing only: what is booked is the offer it came from, found again by its `offerId`.
FlightFare offerLeg(FlightFare offer, FlightLeg leg) {
  final slices = groupSegmentsBySlice(offer.segments);
  final at = leg == FlightLeg.outbound ? 0 : 1;
  final slice = at < slices.length ? slices[at] : null;
  final segments = slice?.segments ?? const <FlightSegment>[];
  final minutes = slice != null && slice.index < offer.sliceDurations.length ? offer.sliceDurations[slice.index] : null;
  return offer.copyWith(
    segments: [for (final s in segments) s.withIndex(0)],
    sliceDurations: minutes == null ? const [] : [minutes],
    totalDuration: minutes ?? 0,
    totalStops: segments.isEmpty ? 0 : segments.length - 1,
  );
}

/// One offer to an outbound, its cheapest, in the order the outbounds first appear.
List<FlightFare> cheapestPerOutbound(List<FlightFare> offers) {
  final best = <String, FlightFare>{};
  for (final offer in offers) {
    final key = outboundKey(offer);
    final held = best[key];
    if (held == null || offer.price.total < held.price.total) best[key] = offer;
  }
  return best.values.toList();
}

/// Each outbound once, for the filter panel to count: refundable if any fare it is sold at is.
List<FlightFare> outboundsForPanel(List<FlightFare> offers) {
  final refundable = {for (final o in offers) if (offerIsRefundable(o)) outboundKey(o)};
  return [
    for (final o in cheapestPerOutbound(offers))
      o.copyWith(farePolicy: () => null, refundable: refundable.contains(outboundKey(o))),
  ];
}
