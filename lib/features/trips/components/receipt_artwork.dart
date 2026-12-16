import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/features/trips/models/trip_booking.dart';
import 'package:cheapest_go_mobile/shared/components/airline_badge.dart';
import 'package:cheapest_go_mobile/shared/lib/hotel_image.dart';

class ReceiptHotelPhoto extends StatelessWidget {
  const ReceiptHotelPhoto({required this.hotel, super.key});
  final HotelStayBooking hotel;

  @override
  Widget build(BuildContext context) {
    final source = hotel.propertyImage;
    if (source == null || Uri.tryParse(source)?.scheme != 'https') {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        hotelImage(source, HotelImageSize.card),
        width: double.infinity,
        height: 150,
        fit: BoxFit.cover,
        semanticLabel: hotel.propertyName,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}

class ReceiptAirlineLogo extends StatelessWidget {
  const ReceiptAirlineLogo({required this.segment, super.key});
  final FlightSegment segment;

  @override
  Widget build(BuildContext context) {
    final carrier = segment.airline.trim().toUpperCase();
    final code = RegExp(r'^[A-Z0-9]{2}$').hasMatch(carrier)
        ? carrier
        : RegExp(r'^([A-Z0-9]{2})\s*\d+$').firstMatch(segment.flightNumber.trim().toUpperCase())?.group(1);
    if (code == null || !RegExp(r'[A-Z]').hasMatch(code)) return const SizedBox.shrink();
    return AirlineBadge(code: code, name: segment.airline);
  }
}
