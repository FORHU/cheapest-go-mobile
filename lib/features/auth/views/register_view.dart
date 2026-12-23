import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/features/auth/components/auth_form_widgets.dart';
import 'package:cheapest_go_mobile/features/auth/components/google_auth_button.dart';
import 'package:cheapest_go_mobile/features/auth/contracts/auth_contract.dart';
import 'package:cheapest_go_mobile/features/auth/stores/auth_store.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => authStore.clearError());
    // The password checklist redraws as the password changes.
    _passwordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await authStore.register(
      RegisterInput(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
      ),
      // So a failure speaks the screen's language rather than the server's (#75).
      t: AppLocalizations.of(context)!,
    );
    if (ok && mounted) {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(t.auth_createAccount)),
      body: ListenableBuilder(
        listenable: authStore,
        builder: (context, _) {
          final loading = authStore.isLoading;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthHeader(
                        title: t.auth_createYourAccount,
                        subtitle: t.auth_registerSubtitle,
                      ),
                      const SizedBox(height: 20),
                      if (authStore.errorMessage != null) ...[
                        AuthErrorBanner(message: authStore.errorMessage!),
                        const SizedBox(height: 16),
                      ],
                      // V2's register page offers Google above the form, as Login does. Left
                      // out of a build with no client id, where it could not work.
                      if (env.googleServerClientId.isNotEmpty) ...[
                        GoogleAuthButton(
                          label: t.auth_signUpWithGoogle,
                          enabled: !loading,
                          onPressed: () async {
                            final ok = await authStore.signInWithGoogle(t: AppLocalizations.of(context)!);
                            if (ok && context.mounted) context.go('/');
                          },
                        ),
                        const SizedBox(height: 16),
                        const AuthOrDivider(),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AuthTextField(
                              controller: _firstNameController,
                              label: t.auth_firstName,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.givenName],
                              validator: requiredField(t.auth_firstNameRequired),
                              enabled: !loading,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AuthTextField(
                              controller: _lastNameController,
                              label: t.auth_lastName,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.familyName],
                              // V2 asks only for a first name; a last name is optional
                              // there, which is why no required message exists for it.
                              validator: null,
                              enabled: !loading,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AuthTextField(
                        controller: _emailController,
                        label: t.auth_signIn_emailLabel,
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        validator: (v) => validateEmail(t, v),
                        enabled: !loading,
                      ),
                      const SizedBox(height: 16),
                      AuthPasswordField(
                        controller: _passwordController,
                        label: t.auth_strongPassword,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: (v) => validateNewPassword(t, v),
                        enabled: !loading,
                      ),
                      const SizedBox(height: 8),
                      // The rules, live, as V2 shows them — instead of a helper line that
                      // named only one of the three.
                      PasswordRulesChecklist(password: _passwordController.text),
                      const SizedBox(height: 16),
                      AuthPasswordField(
                        controller: _confirmController,
                        label: t.auth_confirmPassword,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: (v) {
                          if (v == null || v.isEmpty) return t.auth_confirmPasswordRequired;
                          return v == _passwordController.text ? null : t.auth_passwordsDoNotMatch;
                        },
                        onFieldSubmitted: (_) => _submit(),
                        enabled: !loading,
                      ),
                      const SizedBox(height: 24),
                      AuthSubmitButton(
                        label: t.auth_createAccount,
                        isLoading: loading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 16),
                      _AgreeLine(enabled: !loading),
                      const SizedBox(height: 8),
                      // Wrap, as on Login, so the prompt and the link never clip at a large
                      // text scale or in a longer translation.
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            t.auth_haveAccount,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                          ),
                          TextButton(
                            onPressed: loading ? null : () => context.go('/login'),
                            child: Text(t.nav_signIn),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "By signing up you agree to our Terms and Privacy." V2 puts this under the button with both
/// documents linked. V2 writes the joining "and" as a literal; the terms gate's own connector
/// is the translated form of the same word, so a Korean screen does not read "and".
class _AgreeLine extends StatefulWidget {
  const _AgreeLine({required this.enabled});

  final bool enabled;

  @override
  State<_AgreeLine> createState() => _AgreeLineState();
}

class _AgreeLineState extends State<_AgreeLine> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()..onTap = () => _open('/terms');
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()..onTap = () => _open('/privacy');

  void _open(String path) {
    if (widget.enabled) context.push(path);
  }

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final link = TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600);
    return Text.rich(
      TextSpan(
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        children: [
          TextSpan(text: '${t.auth_agreePrefix} '),
          TextSpan(text: t.auth_signIn_termsLink, style: link, recognizer: _terms),
          TextSpan(text: t.legal_termsGate_checkboxConnector),
          TextSpan(text: t.legal_termsGate_privacyLink, style: link, recognizer: _privacy),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
