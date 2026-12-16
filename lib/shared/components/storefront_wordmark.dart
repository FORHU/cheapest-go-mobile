import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';

String storefrontName(String? source) => switch (source?.trim().toLowerCase()) {
  'airanggo' || 'geomeego' => 'AirangGo',
  'cheapestgo' => 'CheapestGo',
  _ => brandName,
};

/// The two storefronts supply separate artwork for light and dark backgrounds.
class StorefrontWordmark extends StatelessWidget {
  const StorefrontWordmark({super.key, required this.height, this.onDark, this.brand});

  final String? brand;
  final double height;
  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final name = storefrontName(brand);
    final airang = name == 'AirangGo';
    final brand = airang ? 'airanggo' : 'cheapestgo';
    final width = height * (airang ? 1402 : 1722) / 312;
    return Image.asset(
      'assets/images/brand/$brand-wordmark-${dark ? 'dark' : 'light'}.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: name,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
    );
  }
}
