import 'package:c2c_kit_flutter/c2c_kit_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Per-app launcher: opens kit screens the way a host product would.
class AppHarnessScreen extends StatefulWidget {
  const AppHarnessScreen({super.key, required this.app});

  final C2cApp app;

  @override
  State<AppHarnessScreen> createState() => _AppHarnessScreenState();
}

class _AppHarnessScreenState extends State<AppHarnessScreen> {
  static const String _demoEmail = 'serhanozgul10@icloud.com';
  static const String _demoPassword = 'Sezenserhan2003.';

  Locale _locale = const Locale('en');
  AuthTokens? _tokens;
  String? _email;
  String? _displayName;

  C2cApp get _app => widget.app;

  Future<void> _onAuth(
    AuthTokens tokens,
    String email, [
    String? displayName,
  ]) async {
    setState(() {
      _tokens = tokens;
      _email = email;
      if (displayName != null) _displayName = displayName;
    });
  }

  void _openLogin() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (loginContext) => C2cLoginScreen(
          app: _app,
          locale: _locale,
          isDebugMode: kDebugMode,
          initialEmail: _email ?? _demoEmail,
          initialDisplayName: _displayName,
          initialPassword: _demoPassword,
          onSignUp: () {
            Navigator.of(loginContext).pop();
            _openSignUp();
          },
          onSuccess: (tokens, email, [displayName]) async {
            Navigator.of(loginContext).pop();
            await _onAuth(tokens, email, displayName);
          },
          onPasskeySuccess: (tokens, email, [displayName]) async {
            Navigator.of(loginContext).pop();
            await _onAuth(tokens, email, displayName);
          },
        ),
      ),
    );
  }

  void _openSignUp() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (signUpContext) => C2cSignUpScreen(
          app: _app,
          locale: _locale,
          isDebugMode: kDebugMode,
          onLoginTap: () {
            Navigator.of(signUpContext).pop();
            _openLogin();
          },
          onSuccess: (AuthTokens tokens, Map<String, dynamic> body) async {
            Navigator.of(signUpContext).pop();
            await _onAuth(tokens, body['email'] as String? ?? '');
          },
        ),
      ),
    );
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (forgotContext) => C2cForgotPasswordScreen(
          app: _app,
          locale: _locale,
          initialEmail: _email ?? _demoEmail,
          onSuccess: () => Navigator.of(forgotContext).pop(),
        ),
      ),
    );
  }

  void _openPrivacy() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrivacyPolicyScreen(locale: _locale),
      ),
    );
  }

  void _openTerms() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TermsAndConditionsScreen(locale: _locale),
      ),
    );
  }

  Future<void> _openPasskeys() async {
    final AuthTokens? tokens = _tokens;
    if (tokens == null) {
      _showNeedLogin();
      return;
    }
    await showC2cPasskeySettings(
      context,
      app: _app,
      accessToken: tokens.cloudAccessToken,
      locale: _locale,
      debugMode: kDebugMode,
    );
  }

  Future<void> _openTwoFa() async {
    final AuthTokens? tokens = _tokens;
    if (tokens == null) {
      _showNeedLogin();
      return;
    }
    await showC2cTwoFaSetup(
      context,
      app: _app,
      accessToken: tokens.cloudAccessToken,
      refreshToken: tokens.cloudRefreshToken,
      locale: _locale,
      userEmail: _email ?? '',
    );
  }

  void _showNeedLogin() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign in first'),
        content: const Text(
          'Passkeys and 2FA need a cloud session. Open Login (or Sign up) first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _logout() {
    setState(() => _tokens = null);
  }

  @override
  Widget build(BuildContext context) {
    final AuthTokens? tokens = _tokens;
    final bool signedIn = tokens != null;

    return Scaffold(
      backgroundColor: KitColors.background,
      appBar: AppBar(
        backgroundColor: KitColors.surface,
        foregroundColor: KitColors.textPrimary,
        title: Row(
          children: [
            C2cAppLogo(app: _app, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _app.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('EN')),
                ButtonSegment(value: 'de', label: Text('DE')),
              ],
              selected: {_locale.languageCode},
              onSelectionChanged: (Set<String> next) {
                setState(() => _locale = Locale(next.first));
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStatePropertyAll(
                  Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              C2cBrandHeader(
                app: _app,
                locale: _locale,
                compact: true,
                showPunchLine: true,
              ),
              const SizedBox(height: 20),
              if (signedIn) ...[
                _SessionCard(
                  email: _email ?? '',
                  displayName: _displayName,
                  applicationId: _app.applicationId,
                  onLogout: _logout,
                ),
                const SizedBox(height: 20),
                const _SectionLabel('Signed-in flows'),
                const SizedBox(height: 8),
                CustomButton(label: 'Passkeys', onPressed: _openPasskeys),
                const SizedBox(height: 12),
                CustomButton(
                  label: 'Two-factor authentication',
                  onPressed: _openTwoFa,
                ),
                const SizedBox(height: 20),
              ],
              const _SectionLabel('Auth screens'),
              const SizedBox(height: 8),
              CustomButton(label: 'Login', onPressed: _openLogin),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Sign up',
                isOutlined: true,
                onPressed: _openSignUp,
              ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Forgot password',
                isOutlined: true,
                onPressed: _openForgotPassword,
              ),
              const SizedBox(height: 20),
              const _SectionLabel('Legal'),
              const SizedBox(height: 8),
              CustomButton(
                label: 'Privacy Policy',
                isOutlined: true,
                onPressed: _openPrivacy,
              ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Terms & Conditions',
                isOutlined: true,
                onPressed: _openTerms,
              ),
              const SizedBox(height: 24),
              Text(
                'Each button pushes the same kit widget a host app uses '
                '(C2cLoginScreen, C2cSignUpScreen, …) with '
                'Application-ID: ${_app.applicationId}.',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: KitColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: KitColors.textSecondary,
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.email,
    required this.displayName,
    required this.applicationId,
    required this.onLogout,
  });

  final String email;
  final String? displayName;
  final String applicationId;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KitColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radius16),
        border: Border.all(color: KitColors.primary.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cloud session',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: KitColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            email,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: KitColors.textPrimary,
            ),
          ),
          if (displayName != null && displayName!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              displayName!,
              style: const TextStyle(
                fontSize: 13,
                color: KitColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'Application-ID: $applicationId',
            style: const TextStyle(
              fontSize: 12,
              color: KitColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          CustomButton(
            label: 'Log out',
            isOutlined: true,
            onPressed: onLogout,
          ),
        ],
      ),
    );
  }
}
