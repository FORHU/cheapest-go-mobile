import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';

/// The AirangGo by SHOPRO signature from the v2 storefront.
class AirangGoWordmark extends StatelessWidget {
  const AirangGoWordmark({super.key, this.onDark});

  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? const Color(0xfff1f5f9) : const Color(0xff0f172a);
    return Semantics(
      label: AppLocalizations.of(context)!.footer_shoproService('AirangGo'),
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'airang'),
              TextSpan(text: 'Go', style: TextStyle(fontWeight: FontWeight.w700,
                  color: dark ? const Color(0xff60a5fa) : const Color(0xff2563eb))),
            ]), style: TextStyle(color: foreground, fontSize: 22, letterSpacing: -0.3)),
            const SizedBox(width: 8),
            Text('by', style: TextStyle(color: foreground, fontSize: 12)),
            const SizedBox(width: 6),
            Image.asset(dark ? 'assets/images/shopro_wordmark_dark.png' :
                'assets/images/shopro_wordmark_light.png', height: 14, width: 56),
          ]),
        ),
      ),
    );
  }
}
