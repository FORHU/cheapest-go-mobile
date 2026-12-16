import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';

/// The two storefronts supply separate artwork for light and dark backgrounds.
class StorefrontWordmark extends StatelessWidget {
  const StorefrontWordmark({super.key, required this.height, this.onDark});

  final double height;
  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final airang = brandName == 'AirangGo';
    final brand = airang ? 'airanggo' : 'cheapestgo';
    final width = height * (airang ? 1402 : 1722) / 312;
    return Image.asset(
      'assets/images/brand/$brand-wordmark-${dark ? 'dark' : 'light'}.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: brandName,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
    );
  }
}
