import 'package:flutter/material.dart';

import '../../../constants/apps.dart';
import '../../../constants/colors.dart';
import '../../../constants/dimensions.dart';
import '../../api/auth_api.dart';
import '../../api/models.dart';
import '../../maintenance/maintenance_role.dart';
import '../l10n/kit_l10n.dart';
import '../widgets/c2c_logo.dart';
import '../widgets/custom_message.dart';
import '../widgets/custom_text_field.dart';
import 'c2c_forgot_password_view.dart';
import 'c2c_login_view.dart';
import 'c2c_maintenance_profile_setup_view.dart';
import 'c2c_sign_up_view.dart';

class _RegisteredSession {
  const _RegisteredSession(this.tokens, this.email);

  final AuthTokens tokens;
  final String email;
}

/// Maintenance cloud login. This is the app's default route.
///
/// The role row matches the Handwerker role card. Email and password sit under
/// it. Login ignores the selected role. Register keeps the role and continues
/// through cloud sign-up, then maintenance profile setup.
class C2cMaintenanceLoginScreen extends StatefulWidget {
  const C2cMaintenanceLoginScreen({
    super.key,
    required this.onLoggedIn,
    this.locale = KitL10n.defaultLocale,
    this.initialEmail,
    this.initialPassword,
    this.isDebugMode = false,
  });

  final Locale locale;

  /// Called after password login, passkey login, or a finished registration.
  final Future<void> Function(AuthTokens tokens, String email) onLoggedIn;

  final String? initialEmail;
  final String? initialPassword;
  final bool isDebugMode;

  @override
  State<C2cMaintenanceLoginScreen> createState() =>
      _C2cMaintenanceLoginScreenState();
}

class _C2cMaintenanceLoginScreenState extends State<C2cMaintenanceLoginScreen> {
  static const Color _backdrop = Color(0xFF243044);
  static const Color _accent = Color(0xFF0B5FFF);
  static const Color _titleColor = Color(0xFF0E1C33);
  static const Color _mutedIcon = Color(0xFF8E97A6);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;

  MaintenanceRole _role = MaintenanceRole.worker;
  bool _loading = false;
  bool _passkeyFlow = false;

  KitL10n get _l10n => KitL10n(widget.locale);

  @override
  void initState() {
    super.initState();
    final bool debug = widget.isDebugMode;
    _emailController = TextEditingController(
      text: widget.initialEmail ?? (debug ? 'serhanozgul10@icloud.com' : ''),
    );
    _passwordController = TextEditingController(
      text: widget.initialPassword ?? (debug ? 'Sezenserhan2003.' : ''),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    final String email = _emailController.text.trim();
    final String password = _passwordController.text;
    setState(() {
      _loading = true;
      _passkeyFlow = false;
    });
    try {
      final LoginResult result = await C2cKitAuthApi.login(
        app: C2cApp.maintenance,
        email: email,
        password: password,
      );
      if (!mounted) return;
      switch (result) {
        case LoginSuccess(:final tokens):
          await widget.onLoggedIn(tokens, email);
        case LoginRequires2Fa challenge:
          final LoginSuccess? verified = await C2cLoginTwoFaView.show(
            context,
            app: C2cApp.maintenance,
            locale: widget.locale,
            tempToken: challenge.tempToken,
            method: challenge.method,
            email: email,
          );
          if (verified != null && mounted) {
            await widget.onLoggedIn(verified.tokens, email);
          }
        case LoginFailure(:final message):
          showCustomMessage(context, message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _continueWithPasskey() async {
    final KitL10n l10n = _l10n;
    final bool supported = await c2cPasskeysSupported();
    if (!mounted) return;
    if (!supported) {
      showCustomMessage(context, l10n.passkeyUnavailable, isError: true);
      return;
    }

    String email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      final String? entered = await _promptPasskeyEmail(l10n);
      if (!mounted || entered == null) return;
      email = entered;
      _emailController.text = email;
    }

    setState(() {
      _loading = true;
      _passkeyFlow = true;
    });
    try {
      final PasskeyAuthResult result =
          await C2cKitAuthApi.authenticateWithPasskey(
            app: C2cApp.maintenance,
            email: email,
            debugMode: widget.isDebugMode,
          );
      if (!mounted) return;
      switch (result) {
        case PasskeyAuthSuccess(:final tokens):
          await widget.onLoggedIn(tokens, email);
        case PasskeyAuthCancelled():
          break;
        case PasskeyAuthFailure(:final message):
          showCustomMessage(context, message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _promptPasskeyEmail(KitL10n l10n) {
    final TextEditingController controller = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.passkeyEmailTitle),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.passkeyEmailBody,
                  style: const TextStyle(
                    fontSize: 14,
                    color: KitColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppDimensions.spacing16),
                CustomTextField(
                  label: l10n.emailAddress,
                  l10n: l10n,
                  controller: controller,
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.fieldRequired(l10n.emailAddress);
                    }
                    if (!value.contains('@')) return l10n.invalidEmail;
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                if (formKey.currentState?.validate() != true) return;
                Navigator.of(dialogContext).pop(controller.text.trim());
              },
              child: Text(l10n.continueLabel),
            ),
          ],
        );
      },
    ).whenComplete(controller.dispose);
  }

  Future<void> _openForgotPassword() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => C2cForgotPasswordScreen(
          app: C2cApp.maintenance,
          locale: widget.locale,
          initialEmail: _emailController.text.trim().isEmpty
              ? null
              : _emailController.text.trim(),
          onSuccess: () {
            if (!context.mounted) return;
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  Future<void> _openRegister() async {
    final MaintenanceRole role = _role;
    final _RegisteredSession? session = await Navigator.of(context)
        .push<_RegisteredSession>(
          MaterialPageRoute<_RegisteredSession>(
            builder: (BuildContext signUpContext) {
              return C2cSignUpScreen(
                app: C2cApp.maintenance,
                locale: widget.locale,
                isDebugMode: widget.isDebugMode,
                onLoginTap: () => Navigator.of(signUpContext).pop(),
                onSuccess:
                    (
                      AuthTokens tokens,
                      Map<String, dynamic> body, {
                      String? checkoutUrl,
                    }) async {
                      final bool? done = await Navigator.of(signUpContext)
                          .push<bool>(
                            MaterialPageRoute<bool>(
                              builder: (_) => C2cMaintenanceProfileSetupScreen(
                                role: role,
                                signupBody: body,
                                accessToken: tokens.applicationAccessToken,
                                locale: widget.locale,
                                isDebugMode: widget.isDebugMode,
                              ),
                            ),
                          );
                      if (done == true && signUpContext.mounted) {
                        final String email =
                            (body['email'] as String?)?.trim() ?? '';
                        Navigator.of(signUpContext).pop(
                          _RegisteredSession(tokens, email),
                        );
                      }
                    },
              );
            },
          ),
        );
    if (session == null || !mounted) return;
    await widget.onLoggedIn(session.tokens, session.email);
  }

  @override
  Widget build(BuildContext context) {
    final KitL10n l10n = _l10n;
    return Scaffold(
      backgroundColor: _backdrop,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 36,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const C2cLogo(size: 78),
                        const SizedBox(height: 18),
                        Material(
                          color: KitColors.white,
                          elevation: 10,
                          shadowColor: Colors.black26,
                          borderRadius: BorderRadius.circular(28),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 8, 14, 22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _titleRow(l10n),
                                const SizedBox(height: 8),
                                _roleRow(
                                  role: MaintenanceRole.worker,
                                  label: l10n.craftsman,
                                  icon: Icons.handyman,
                                ),
                                _roleRow(
                                  role: MaintenanceRole.manager,
                                  label: l10n.propertyManager,
                                  icon: Icons.apartment,
                                ),
                                _roleRow(
                                  role: MaintenanceRole.landlord,
                                  label: l10n.owner,
                                  icon: Icons.home_outlined,
                                ),
                                const SizedBox(height: 18),
                                Form(
                                  key: _formKey,
                                  child: Column(
                                    children: [
                                      CustomTextField(
                                        label: l10n.emailAddress,
                                        l10n: l10n,
                                        controller: _emailController,
                                        prefixIcon: Icons.email_outlined,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        validator: (String? value) {
                                          if (value == null ||
                                              value.trim().isEmpty) {
                                            return l10n.fieldRequired(
                                              l10n.emailAddress,
                                            );
                                          }
                                          if (!value.contains('@')) {
                                            return l10n.invalidEmail;
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 14),
                                      CustomTextField(
                                        label: l10n.password,
                                        l10n: l10n,
                                        controller: _passwordController,
                                        prefixIcon: Icons.lock_outline,
                                        obscureText: true,
                                      ),
                                    ],
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _loading
                                        ? null
                                        : _openForgotPassword,
                                    child: Text(
                                      l10n.forgotPassword,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: _accent,
                                      ),
                                    ),
                                  ),
                                ),
                                _primaryButton(
                                  label: l10n.login,
                                  loading: _loading && !_passkeyFlow,
                                  onPressed: _loading ? null : _submit,
                                ),
                                const SizedBox(height: 12),
                                _outlineButton(
                                  label: l10n.continueWithPasskey,
                                  loading: _loading && _passkeyFlow,
                                  onPressed: _loading
                                      ? null
                                      : _continueWithPasskey,
                                ),
                                const SizedBox(height: 4),
                                TextButton(
                                  onPressed: _loading ? null : _openRegister,
                                  child: Text(
                                    l10n.signUp,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: _accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _titleRow(KitL10n l10n) {
    return SizedBox(
      height: 78,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: Text(
              l10n.maintenanceUseAsTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: _titleColor,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(
                Icons.cancel_outlined,
                color: Color(0xFF6B7280),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roleRow({
    required MaintenanceRole role,
    required String label,
    required IconData icon,
  }) {
    final bool selected = _role == role;
    final Color color = selected ? _accent : _titleColor;
    return InkWell(
      onTap: () => setState(() => _role = role),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Checkbox(
              value: selected,
              activeColor: _accent,
              side: BorderSide(
                color: selected ? _accent : const Color(0xFFC5CAD3),
                width: 1.6,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onChanged: (_) => setState(() => _role = role),
            ),
            Icon(icon, color: selected ? _accent : _mutedIcon, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _primaryButton({
    required String label,
    required bool loading,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          disabledBackgroundColor: _accent.withValues(alpha: 0.55),
          foregroundColor: KitColors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: KitColors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: KitColors.white,
                ),
              ),
      ),
    );
  }

  Widget _outlineButton({
    required String label,
    required bool loading,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: loading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: _accent,
          side: const BorderSide(color: _accent, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: _accent,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
