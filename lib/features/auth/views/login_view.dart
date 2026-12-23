import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/shared/components/airanggo_wordmark.dart';
import 'package:go_router/go_router.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/language_picker.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:cheapest_go_mobile/features/auth/components/auth_form_widgets.dart';
import 'package:cheapest_go_mobile/features/auth/components/google_auth_button.dart';
import 'package:cheapest_go_mobile/features/auth/stores/auth_store.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => authStore.clearError());
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final t = AppLocalizations.of(context)!;
    final ok = await authStore.login(
      _emailController.text.trim(),
      _passwordController.text,
      t: t,
    );
    if (ok && mounted) {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: brandName == 'AirangGo'
            ? const AirangGoWordmark(scale: 1.5)
            : Text(t.auth_signIn_title),
        // The app opens in Korean. Without this, a reader who cannot find their way around
        // the sign-in form has no way out of it.
        actions: const [LanguageAction(), SizedBox(width: 4)],
      ),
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
                      AuthHeader(title: t.auth_welcomeBack, subtitle: t.auth_signInToContinue),
                      const SizedBox(height: 24),
                      if (authStore.errorMessage != null) ...[
                        AuthErrorBanner(message: authStore.errorMessage!),
                        const SizedBox(height: 16),
                      ],
                      if (authStore.mock) ...[
                        _DemoAccountCard(
                          enabled: !loading,
                          onUse: () {
                            _emailController.text = kDemoUser.email;
                            _passwordController.text = kDemoPassword;
                            _submit();
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Above the divider, as V2's login has it: the quickest way in comes
                      // first, and the form is the alternative. Absent entirely when the
                      // build has no client id — an offer that cannot work is worse than
                      // none. See #45.
                      if (env.googleServerClientId.isNotEmpty) ...[
                        GoogleAuthButton(
                          label: t.auth_signInWithGoogle,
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
                        validator: (v) => validateSignInPassword(t, v),
                        onFieldSubmitted: (_) => _submit(),
                        enabled: !loading,
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: loading ? null : () => context.push('/forgot-password'),
                          child: Text(t.auth_forgotPasswordQ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      AuthSubmitButton(
                        // V2 hard-codes this one as a literal, which is a defect there rather
                        // than copy to mirror: Design Parity is V2's own en/ja/ko/zh, and a
                        // literal is in none of them. Carried across unchanged it left the
                        // primary action on a Korean screen reading "Sign In" in English.
                        // `nav_signIn` is V2's own string for this action and is translated in
                        // all four. The title above stays the longer 'Sign in to {brand}'.
                        label: t.nav_signIn,
                        isLoading: loading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 16),
                      // Wrap, not Row: the prompt and the button together overflow a handset
                      // at a larger text scale, and the translations are longer than the
                      // English. Wrapping onto a second line costs nothing and never clips.
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            t.auth_noAccount,
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                          TextButton(
                            onPressed: loading ? null : () => context.push('/register'),
                            child: Text(t.auth_createOne),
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

/// Test-build helper: shows the default account and signs in with it.
class _DemoAccountCard extends StatelessWidget {
  const _DemoAccountCard({required this.enabled, required this.onUse});

  final bool enabled;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(Icons.person_pin_rounded, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Demo account',
                  style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer),
                ),
                Text(
                  '${kDemoUser.email}\nPassword: $kDemoPassword',
                  style: TextStyle(fontSize: 12, color: scheme.onPrimaryContainer),
                ),
              ],
            ),
          ),
          TextButton(onPressed: enabled ? onUse : null, child: const Text('Use')),
        ],
      ),
    );
  }
}
