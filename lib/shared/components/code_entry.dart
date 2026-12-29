import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/account/email_code.dart';

/// Where a person types the six-digit code from their email, with a way to have it sent again.
/// V2's `code-entry.tsx`, used by sign-up and by the account page; the caller says what the code
/// does, and throws what the API refused it with.
class CodeEntry extends StatefulWidget {
  const CodeEntry({
    required this.onConfirm,
    required this.onResend,
    required this.sentAt,
    this.confirmLabel,
    super.key,
  });

  final Future<void> Function(String code) onConfirm;
  final Future<void> Function() onResend;

  /// When the last code went, so the resend waits the minute the API asks for.
  final DateTime sentAt;
  final String? confirmLabel;

  @override
  State<CodeEntry> createState() => _CodeEntryState();
}

class _CodeEntryState extends State<CodeEntry> {
  final _code = TextEditingController();
  Timer? _tick;
  bool _confirming = false;
  bool _resending = false;
  bool _resent = false;
  String? _error;

  int get _wait {
    final left = widget.sentAt.add(resendWait).difference(DateTime.now());
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  @override
  void initState() {
    super.initState();
    _startTick();
  }

  @override
  void didUpdateWidget(CodeEntry old) {
    super.didUpdateWidget(old);
    if (old.sentAt != widget.sentAt) _startTick();
  }

  /// Counts the minute down, and stops once it has run out.
  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_wait == 0) timer.cancel();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_confirming || _resending) return;
    final t = AppLocalizations.of(context)!;
    if (_code.text.length != 6) {
      setState(() => _error = t.auth_code_errorFormat);
      return;
    }
    setState(() {
      _confirming = true;
      _error = null;
    });
    try {
      await widget.onConfirm(_code.text);
    } catch (error) {
      if (mounted) setState(() => _error = codeErrorMessage(t, error));
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _resend() async {
    final t = AppLocalizations.of(context)!;
    setState(() {
      _resending = true;
      _resent = false;
      _error = null;
    });
    try {
      await widget.onResend();
      if (mounted) {
        setState(() {
          _resent = true;
          _code.clear();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = codeErrorMessage(t, error));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final wait = _wait;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 8),
          decoration: InputDecoration(
            labelText: t.auth_code_label,
            hintText: '123456',
            errorText: _error,
            errorMaxLines: 3,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _confirm(),
        ),
        if (_resent && _error == null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(t.auth_code_resent, style: small?.copyWith(color: theme.colorScheme.primary)),
          ),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _confirming || _resending ? null : _confirm,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: _confirming
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(widget.confirmLabel ?? t.auth_code_confirm),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(t.auth_code_spam, style: small),
            TextButton(
              onPressed: wait > 0 || _confirming || _resending ? null : _resend,
              child: Text(wait > 0 ? t.auth_code_resendIn(wait) : t.auth_code_resend),
            ),
          ],
        ),
      ],
    );
  }
}
