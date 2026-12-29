import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:cheapest_go_mobile/features/flights/lib/flight_utils.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_rules.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounge_widgets.dart';
import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';

/// The lounges in the terminal a flight leaves from, at the foot of its card: "3 lounges in
/// Terminal 1 from $35", which opens and closes them. V2's `flight-card-lounges.tsx`.
///
/// Each is a ticket that opens LoungePair in the browser. Under them, beside the note that they are
/// not part of the fare, "Compare lounges" opens the page for everything at the airport.
class FlightCardLounges extends StatelessWidget {
  const FlightCardLounges({
    required this.found,
    required this.open,
    required this.onToggle,
    this.onCompare,
    super.key,
  });

  final TerminalLounges found;
  final bool open;
  final VoidCallback onToggle;

  /// Null where there is nothing more at the airport to see.
  final VoidCallback? onCompare;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final skin = LoungeSkin.of(context);
    final terminal = t.flights_itinerary_terminal(found.terminal);
    // Cheapest first, unpriced last: the first priced one is the cheapest.
    final cheapest = found.lounges.map(loungePriceText).nonNulls.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(painter: DashedRule(skin.hairline), size: const Size(double.infinity, 1)),
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: withCount(
                              t.flights_lounges_inCard_count(found.lounges.length, terminal),
                              found.lounges.length,
                            ),
                            style: TextStyle(fontWeight: FontWeight.w600, color: skin.title),
                          ),
                          if (cheapest != null)
                            TextSpan(
                              text: ' ${t.flights_lounges_inCard_from(cheapest)}',
                              style: TextStyle(color: skin.muted),
                            ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 14, height: 1.35),
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(LucideIcons.chevronDown, size: 20, color: skin.title),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: const Cubic(0.04, 0.62, 0.23, 0.98),
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, lounge) in found.lounges.indexed) ...[
                              if (i > 0) const SizedBox(width: 12),
                              _LoungeTicket(lounge: lounge, terminal: terminal),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.flights_lounges_inCard_notInFare(loungePartnerName),
                            style: TextStyle(fontSize: 13, height: 1.35, color: skin.muted),
                          ),
                          if (onCompare == null)
                            const SizedBox(height: 10)
                          else
                            Semantics(
                              label: t.flights_lounges_compareAt(found.at.label),
                              button: true,
                              excludeSemantics: true,
                              onTap: onCompare,
                              child: InkWell(
                                onTap: onCompare,
                                child: SizedBox(
                                  height: 44,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        t.flights_lounges_compare,
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: skin.link),
                                      ),
                                      Icon(LucideIcons.chevronRight, size: 16, color: skin.link),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// One lounge as a ticket: its photo, name, terminal and "From" price, and past the tear line
/// which side of security it is on, left off when LoungePair does not say.
class _LoungeTicket extends StatelessWidget {
  const _LoungeTicket({required this.lounge, required this.terminal});

  final Lounge lounge;
  final String terminal;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final skin = LoungeSkin.of(context);
    final price = loungePriceText(lounge);
    final side = securitySide(lounge.location);
    return SizedBox(
      width: 236,
      child: Material(
        color: skin.ticket,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openLounge(context, lounge),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(height: 84, child: LoungePhoto(lounge)),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      lounge.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w700, color: skin.title),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            terminal,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: skin.text),
                          ),
                        ),
                        if (price != null)
                          Text(
                            t.flights_lounges_fromPrice(price),
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: skin.title),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (side != null) ...[
                CustomPaint(painter: DashedRule(skin.hairline), size: const Size(double.infinity, 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Text(
                    (side == SecuritySide.after
                            ? t.flights_lounges_inCard_afterSecurity
                            : t.flights_lounges_inCard_beforeSecurity)
                        .toUpperCase(),
                    style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w600, color: skin.muted),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A dashed line across the top of a section.
class DashedRule extends CustomPainter {
  const DashedRule(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(DashedRule old) => old.color != color;
}
