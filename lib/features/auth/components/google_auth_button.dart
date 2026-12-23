import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';

// Shared by Login and Register, which both offer Google above the form, as V2 does.

/// "Sign in with Google" (or "Sign up with Google"), as V2 draws it: a plain bordered button with the mark, not the
/// brand blue — the form's own button is the one that should carry the weight.
class GoogleAuthButton extends StatelessWidget {
  const GoogleAuthButton({super.key, required this.label, required this.enabled, required this.onPressed});

  /// Sign in on Login, sign up on Register: V2 words the same button for the screen.
  final String label;

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: theme.dividerColor),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Google's mark is a trademark and not ours to redraw; its four colours in a
            // simple glyph is the closest honest thing without bundling their asset.
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle),
              child: const Text(
                'G',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF4285F4)),
              ),
            ),
            const SizedBox(width: 10),
            Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// The word "or" on a rule, between the two ways in.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Divider(color: theme.dividerColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(t.auth_signIn_orDivider, style: theme.textTheme.bodySmall),
        ),
        Expanded(child: Divider(color: theme.dividerColor)),
      ],
    );
  }
}
