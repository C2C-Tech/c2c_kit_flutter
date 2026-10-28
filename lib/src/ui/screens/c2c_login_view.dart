import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../constants/apps.dart';
import '../../../constants/colors.dart';
import '../../../constants/dimensions.dart';
import '../../api/auth_api.dart';
import '../../api/models.dart';
import '../l10n/kit_l10n.dart';
import '../widgets/c2c_auth_shell.dart';
import '../widgets/c2c_brand_header.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_message.dart';
import '../widgets/custom_section_title.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/kit_pin_field.dart';
import '../widgets/kit_surface_card.dart';
import 'c2c_forgot_password_view.dart';

/// Reusable login form. Host apps wrap this in their own route.
class C2cLoginView extends StatefulWidget {
  const C2cLoginView({
    super.key,
    required this.app,
    required this.onSuccess,
    this.onPasskeySuccess,
    this.locale = KitL10n.defaultLocale,
    this.onSignUp,
    this.initialEmail,
    this.initialDisplayName,
    this.initialPassword,
    this.isDebugMode = false,
  });

  final C2cApp app;
  final Locale locale;
  final Future<void> Function(AuthTokens tokens, String email, [String? displayName])
      onSuccess;

  /// Called after a passkey sign-in. The button is hidden when this is null.
  final Future<void> Function(AuthTokens tokens, String email, [String? displayName])?
      onPasskeySuccess;

  final VoidCallback? onSignUp;
  final String? initialEmail;

  /// Prefills the optional PPM name field and drives the personalized greeting.
  final String? initialDisplayName;

  /// Pre-fills the password field. Used by the example harness.
  final String? initialPassword;

  /// When true, pre-fills a placeholder password when [initialPassword] is null.
  final bool isDebugMode;

  @override
  State<C2cLoginView> createState() => _C2cLoginViewState();
}

class _C2cLoginViewState extends State<C2cLoginView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  TextEditingController? _displayNameController;
  bool _loading = false;
  bool _passkeyFlow = false;
  bool _passkeysSupported = false;
  bool _autoPasskeyAttempted = false;

  KitL10n get _l10n => KitL10n(widget.locale);

  bool get _askDisplayName => widget.app == C2cApp.ppm;

  String? get _displayNameOrNull {
    final String? raw = _displayNameController?.text.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  bool get _shouldAutoPasskey {
    final String email = (widget.initialEmail ?? '').trim();
    return widget.onPasskeySuccess != null &&
        email.isNotEmpty &&
        email.contains('@');
  }

  @override
  void initState() {
    super.initState();
    final debug = widget.isDebugMode;
    _emailController = TextEditingController(text: widget.initialEmail ?? "");
    _passwordController = TextEditingController(
      text: widget.initialPassword ?? (debug ? 'c2C@123456' : ''),
    );
    if (_askDisplayName) {
      _displayNameController = TextEditingController(
        text: widget.initialDisplayName ?? '',
      );
    }
    if (widget.onPasskeySuccess != null) {
      _loadPasskeySupport();
    }
  }

  Future<void> _loadPasskeySupport() async {
    final bool supported = await c2cPasskeysSupported();
    if (!mounted) return;
    setState(() => _passkeysSupported = supported);
    if (!supported || !_shouldAutoPasskey) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _autoPasskeyAttempted || _loading) return;
      _autoPasskeyAttempted = true;
      _continueWithPasskey(showErrors: false);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController?.dispose();
    super.dispose();
  }

  Future<void> _openForgotPassword() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => C2cForgotPasswordScreen(
          app: widget.app,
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _loading = true;
      _passkeyFlow = false;
    });
    try {
      final LoginResult result = await C2cKitAuthApi.login(
        app: widget.app,
        email: email,
        password: password,
      );

      if (!mounted) return;

      switch (result) {
        case LoginSuccess(:final tokens):
          await widget.onSuccess(tokens, email, _displayNameOrNull);
        case LoginRequires2Fa challenge:
          final loginSucess = await C2cLoginTwoFaView.show(
            context,
            app: widget.app,
            locale: widget.locale,
            tempToken: challenge.tempToken,
            method: challenge.method,
            email: email,
          );
          if (loginSucess != null && mounted) {
            await widget.onSuccess(
              loginSucess.tokens,
              email,
              _displayNameOrNull,
            );
          }

        case LoginFailure(:final message):
          showCustomMessage(context, message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _continueWithPasskey({bool showErrors = true}) async {
    final KitL10n l10n = _l10n;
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
            app: widget.app,
            email: email,
            debugMode: widget.isDebugMode,
          );
      if (!mounted) return;
      switch (result) {
        case PasskeyAuthSuccess(:final tokens):
          await widget.onPasskeySuccess?.call(
            tokens,
            email,
            _displayNameOrNull,
          );
        case PasskeyAuthCancelled():
          break;
        case PasskeyAuthFailure(:final message):
          if (showErrors) {
            showCustomMessage(context, message, isError: true);
          }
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
          content: SingleChildScrollView(
            child: Form(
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

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final TextEditingController? nameController = _displayNameController;

    return C2cAuthShell(
      app: widget.app,
      locale: widget.locale,
      showPunchLine: false,
      title: l10n.loginTitle(
        widget.app,
        displayName: _askDisplayName
            ? (nameController?.text ?? widget.initialDisplayName)
            : null,
      ),
      child: KitSurfaceCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Form(
              key: _formKey,
              child: Column(
                children: [
                  if (nameController != null) ...[
                    CustomTextField(
                      label: l10n.name,
                      l10n: l10n,
                      controller: nameController,
                      prefixIcon: Icons.person_outline,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: AppDimensions.spacing16),
                  ],
                  CustomTextField(
                    label: l10n.emailAddress,
                    l10n: l10n,
                    controller: _emailController,
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return l10n.fieldRequired(l10n.emailAddress);
                      }
                      if (!value.contains('@')) return l10n.invalidEmail;
                      return null;
                    },
                  ),
                  const SizedBox(height: AppDimensions.spacing16),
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
                onPressed: _loading ? null : _openForgotPassword,
                child: Text(
                  l10n.forgotPassword,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KitColors.primary,
                  ),
                ),
              ),
            ),
            CustomButton(
              label: l10n.login,
              isLoading: _loading && !_passkeyFlow,
              onPressed: _loading ? null : _submit,
            ),
            if (_passkeysSupported && widget.onPasskeySuccess != null) ...[
              const SizedBox(height: AppDimensions.spacing12),
              CustomButton(
                label: l10n.continueWithPasskey,
                isOutlined: true,
                isLoading: _loading && _passkeyFlow,
                onPressed: _loading ? null : _continueWithPasskey,
              ),
            ],
            if (widget.onSignUp != null) ...[
              const SizedBox(height: AppDimensions.spacing12),
              CustomButton(
                label: l10n.signUp,
                isOutlined: true,
                onPressed: widget.onSignUp,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full-screen wrapper for [C2cLoginView].
class C2cLoginScreen extends StatelessWidget {
  const C2cLoginScreen({
    super.key,
    required this.app,
    required this.onSuccess,
    this.onPasskeySuccess,
    this.locale = KitL10n.defaultLocale,
    this.onSignUp,
    this.initialEmail,
    this.initialDisplayName,
    this.initialPassword,
    this.isDebugMode = false,
    this.handleTwoFaInternally = true,
  });

  final C2cApp app;
  final Locale locale;
  final Future<void> Function(
    AuthTokens authTokens,
    String email, [
    String? displayName,
  ]) onSuccess;
  final Future<void> Function(
    AuthTokens authTokens,
    String email, [
    String? displayName,
  ])? onPasskeySuccess;

  final VoidCallback? onSignUp;
  final String? initialEmail;
  final String? initialDisplayName;
  final String? initialPassword;
  final bool isDebugMode;
  final bool handleTwoFaInternally;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitColors.background,
      body: C2cLoginView(
        app: app,
        locale: locale,
        onSuccess: onSuccess,
        onPasskeySuccess: onPasskeySuccess,
        onSignUp: onSignUp,
        initialEmail: initialEmail,
        initialDisplayName: initialDisplayName,
        initialPassword: initialPassword,
        isDebugMode: isDebugMode,
      ),
    );
  }
}

/// Login 2FA challenge UI (dialog on web, screen elsewhere).
class C2cLoginTwoFaView extends StatefulWidget {
  const C2cLoginTwoFaView({
    super.key,
    required this.app,
    required this.tempToken,
    required this.method,
    required this.email,
    this.locale = KitL10n.defaultLocale,
    this.isDialog = false,
  });

  final C2cApp app;
  final Locale locale;
  final String tempToken;
  final TwoFaMethod method;
  final String email;
  final bool isDialog;

  /// Shows dialog on web / pushed route on mobile. Returns tokens on success.
  static Future<LoginSuccess?> show(
    BuildContext context, {
    required C2cApp app,
    required String tempToken,
    required TwoFaMethod method,
    required String email,
    Locale locale = KitL10n.defaultLocale,
  }) {
    final view = C2cLoginTwoFaView(
      app: app,
      locale: locale,
      tempToken: tempToken,
      method: method,
      email: email,
      isDialog: kIsWeb,
    );

    final l10n = KitL10n(locale);

    if (kIsWeb) {
      return showDialog<LoginSuccess>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Dialog(
          backgroundColor: KitColors.surface,
          surfaceTintColor: KitColors.surface,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radius16),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
            child: Material(
              color: KitColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.radius16),
              clipBehavior: Clip.antiAlias,
              child: view,
            ),
          ),
        ),
      );
    }

    return Navigator.of(context).push<LoginSuccess>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: KitColors.background,
          appBar: CustomAppBar(title: l10n.twoFactorAuth, app: app),
          body: SafeArea(child: view),
        ),
      ),
    );
  }

  @override
  State<C2cLoginTwoFaView> createState() => _C2cLoginTwoFaViewState();
}

class _C2cLoginTwoFaViewState extends State<C2cLoginTwoFaView> {
  static const _otpLength = 6;
  String _otp = '';
  bool _loading = false;

  KitL10n get _l10n => KitL10n(widget.locale);

  Future<void> _submit() async {
    final l10n = _l10n;
    if (_otp.length < _otpLength || _otp.contains(RegExp(r'[^0-9]'))) {
      showCustomMessage(context, l10n.completeSixDigitCode, isError: true);
      return;
    }

    setState(() => _loading = true);
    try {
      final result = await C2cKitAuthApi.verifyLogin2Fa(
        app: widget.app,
        tempToken: widget.tempToken,
        code: _otp.trim(),
      );

      if (!mounted) return;

      switch (result) {
        case LoginSuccess success:
          Navigator.of(context).pop(success);
        case LoginFailure(:final message, :final statusCode):
          if (statusCode == 401) {
            Navigator.of(context).pop();
          }
          showCustomMessage(context, message, isError: true);
        case LoginRequires2Fa():
          // Unreachable from /2fa/verify — kept for sealed LoginResult exhaustiveness.
          break;
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = AppDimensions.contentPadding(context);
    final isEmail = widget.method == TwoFaMethod.email;
    final l10n = _l10n;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.isDialog) ...[
          C2cBrandHeader(
            app: widget.app,
            locale: widget.locale,
            title: l10n.twoFactorAuth,
            compact: true,
            showPunchLine: false,
          ),
          const SizedBox(height: AppDimensions.spacing24),
        ],
        KitSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomSectionTitle(
                title: l10n.loginTwoFaTitle,
                subtitle: isEmail
                    ? l10n.loginTwoFaEmailSubtitle(widget.email)
                    : l10n.loginTwoFaTotpSubtitle,
              ),
              const SizedBox(height: AppDimensions.spacing24),
              KitPinField(
                length: _otpLength,
                onChanged: (value) => _otp = value,
              ),
              const SizedBox(height: AppDimensions.spacing24),
              CustomButton(
                label: l10n.verify,
                isLoading: _loading,
                onPressed: _loading ? null : _submit,
              ),
              const SizedBox(height: AppDimensions.spacing12),
              CustomButton(
                label: l10n.cancel,
                isOutlined: true,
                onPressed: _loading ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.isDialog) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: KitColors.primary.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.twoFactorAuth,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: KitColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _loading
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  color: KitColors.textSecondary,
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(padding),
              child: content,
            ),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(padding),
      child: content,
    );
  }
}
