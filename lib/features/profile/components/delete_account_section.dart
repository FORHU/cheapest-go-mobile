import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/account/account_details.dart';
import 'package:cheapest_go_mobile/shared/components/auth_form_widgets.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';

/// The account holder deletes their own account: V2's `delete-account-section.tsx`, on api-v2's
/// `DELETE /users/me`.
///
/// Two steps on purpose: the box says it cannot be undone, and an account with a password enters
/// it, as the API requires. One made through Google has none, so the box is all it asks. What is
/// removed and what is kept is said before the button: bookings stay, and still go ahead.
class DeleteAccountSection extends StatefulWidget {
    const DeleteAccountSection({required this.hasPassword, required this.onDeleted, super.key});

    /// Null while it is not known yet.
    final bool? hasPassword;

    /// The account is gone from the server; this device still has to let go of it.
    final VoidCallback onDeleted;

    @override
    State<DeleteAccountSection> createState() => _DeleteAccountSectionState();
}

class _DeleteAccountSectionState extends State<DeleteAccountSection> {
    final _password = TextEditingController();
    bool _confirmed = false;
    bool _busy = false;
    String? _error;

    bool get _ready =>
        _confirmed && !_busy && widget.hasPassword != null && (!widget.hasPassword! || _password.text.isNotEmpty);

    @override
    void dispose() {
        _password.dispose();
        super.dispose();
    }

    Future<void> _delete() async {
        final t = AppLocalizations.of(context)!;
        FocusScope.of(context).unfocus();
        setState(() {
            _busy = true;
            _error = null;
        });
        try {
            await accountDetailsApi.deleteAccount(password: widget.hasPassword! ? _password.text : null);
            widget.onDeleted();
        } catch (error) {
            if (!mounted) return;
            setState(() {
                _busy = false;
                _error = switch (error is ApiError ? error.code : null) {
                    'PASSWORD_REQUIRED' => t.account_deleteAccount_errors_passwordRequired,
                    'INVALID_CREDENTIALS' => t.account_deleteAccount_errors_invalidPassword,
                    'FORBIDDEN' => t.account_deleteAccount_errors_staff,
                    _ => t.account_deleteAccount_errors_generic,
                };
            });
        }
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final muted = TextStyle(fontSize: 13, height: 1.4, color: c.textMuted);

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                Text(t.account_deleteAccount_title,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: TwPalette.red600)),
                const SizedBox(height: 8),
                Text(t.account_deleteAccount_intro, style: muted),
                const SizedBox(height: 8),
                Text(t.account_deleteAccount_keeps, style: muted),
                CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _confirmed,
                    onChanged: _busy ? null : (v) => setState(() => _confirmed = v ?? false),
                    title: Text(t.account_deleteAccount_confirm, style: TextStyle(fontSize: 14, color: c.textPrimary)),
                ),
                if (widget.hasPassword ?? false) ...[
                    AuthPasswordField(
                        controller: _password,
                        label: t.account_deleteAccount_password,
                        helperText: t.account_deleteAccount_passwordHint,
                        enabled: !_busy,
                    ),
                    const SizedBox(height: 8),
                ],
                if (_error != null)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Semantics(
                            liveRegion: true,
                            child: Text(_error!, style: const TextStyle(fontSize: 13, color: TwPalette.red600)),
                        ),
                    ),
                Align(
                    alignment: Alignment.centerLeft,
                    child: ListenableBuilder(
                        listenable: _password,
                        builder: (context, _) => FilledButton.icon(
                            onPressed: _ready ? _delete : null,
                            style: FilledButton.styleFrom(backgroundColor: TwPalette.red600, foregroundColor: Colors.white),
                            icon: _busy
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.delete_outline_rounded, size: 18),
                            label: Text(_busy ? t.account_deleteAccount_deleting : t.account_deleteAccount_button),
                        ),
                    ),
                ),
            ],
        );
    }
}
