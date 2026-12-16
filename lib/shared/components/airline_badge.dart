import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';

/// The airline's logo in a white disc — pics.avs.io's square edition, the two-letter code
/// holding the disc until the image lands and staying if it never does.
class AirlineBadge extends StatelessWidget {
  const AirlineBadge({
    required this.code,
    required this.name,
    this.size = 32,
    super.key,
  });

  final String code;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final iata = code.toUpperCase().substring(0, math.min(3, code.length));
    final fallback = Text(
      iata.isNotEmpty
          ? iata
          : name.substring(0, math.min(2, name.length)).toUpperCase(),
      style: TextStyle(
        fontSize: size * 0.32,
        fontWeight: FontWeight.w700,
        color: TwPalette.slate700,
        letterSpacing: 0.4,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0x0D000000)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: iata.isEmpty
          ? fallback
          : Image(
              image: CachedNetworkImageProvider('https://pics.avs.io/200/200/$iata.png'),
              width: size,
              height: size,
              fit: BoxFit.contain,
              semanticLabel: name,
              loadingBuilder: (context, child, progress) => progress == null
                  ? Padding(padding: const EdgeInsets.all(4), child: child)
                  : fallback,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
