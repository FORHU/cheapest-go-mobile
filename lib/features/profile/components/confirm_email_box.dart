import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/account/account_details.dart';
import 'package:cheapest_go_mobile/shared/account/email_code.dart';
import 'package:cheapest_go_mobile/shared/components/code_entry.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';

/// For an account whose address has never been proved: a way to confirm it with an emailed code.
/// V2's `confirm-email-box.tsx`. Every account made in this app before sign-up asked for a code
/// is one. Nothing stops the account working without it.
class ConfirmEmailBox extends StatefulWidget {
    const ConfirmEmailBox({required this.email, super.key});

    final String email;

    @override
    State<ConfirmEmailBox> createState() => _ConfirmEmailBoxState();
}

class _ConfirmEmailBoxState extends State<ConfirmEmailBox> {
    DateTime? _sentAt;
    bool _sending = false;
    bool _done = false;
    String? _error;

    String get _locale => Localizations.localeOf(context).languageCode;

    Future<void> _start() async {
        final already = await accountDetailsApi.startEmailConfirmation(_locale);
        if (!mounted) return;
        setState(() => already ? _done = true : _sentAt = DateTime.now());
    }

    Future<void> _send() async {
        final t = AppLocalizations.of(context)!;
        setState(() {
            _sending = true;
            _error = null;
        });
        try {
            await _start();
        } catch (error) {
            if (mounted) setState(() => _error = codeErrorMessage(t, error));
        } finally {
            if (mounted) setState(() => _sending = false);
        }
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;

        if (_done) {
            return Semantics(
                liveRegion: true,
                child: Row(
                    children: [
                        const Icon(Icons.check_circle_outline_rounded, size: 18, color: TwPalette.emerald600),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(t.auth_code_confirmed,
                                style: const TextStyle(fontSize: 14, color: TwPalette.emerald600)),
                        ),
                    ],
                ),
            );
        }

        return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: TwPalette.amber500.withValues(alpha: 0.1),
                border: Border.all(color: TwPalette.amber500.withValues(alpha: 0.3)),
                borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Text(t.auth_code_confirmTitle,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary)),
                    const SizedBox(height: 4),
                    Text(t.mobile_auth_codeConfirmBody(widget.email), style: TextStyle(fontSize: 13, color: c.textMuted)),
                    const SizedBox(height: 12),
                    if (_sentAt case final sentAt?)
                        CodeEntry(
                            sentAt: sentAt,
                            onConfirm: (code) async {
                                await accountDetailsApi.confirmEmail(code);
                                if (mounted) setState(() => _done = true);
                            },
                            onResend: _start,
                        )
                    else ...[
                        if (_error != null)
                            Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(_error!, style: const TextStyle(fontSize: 13, color: TwPalette.red600)),
                            ),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton(
                                onPressed: _sending ? null : _send,
                                child: _sending
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : Text(t.auth_code_sendCode),
                            ),
                        ),
                    ],
                ],
            ),
        );
    }
}
