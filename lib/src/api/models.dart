/// Access + refresh token pair returned by login / signup / 2FA verify.
class AuthTokens {
  const AuthTokens({
    required this.applicationAccessToken,
    required this.applicationRefreshToken,
    required this.cloudAccessToken,
    required this.cloudRefreshToken,
  });

  final String applicationAccessToken;
  final String applicationRefreshToken;

  final String cloudAccessToken;
  final String cloudRefreshToken;

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    final application = Map<String, dynamic>.from(
      json['application_token'] as Map,
    );
    final cloud = Map<String, dynamic>.from(json['cloud_token'] as Map);

    return AuthTokens(
      applicationAccessToken: application['access_token'] as String,
      applicationRefreshToken: application['refresh_token'] as String,
      cloudAccessToken:
          (cloud['access_token'] ?? cloud['access_token_']) as String,
      cloudRefreshToken: cloud['refresh_token'] as String,
    );
  }
}

/// Optional Stripe Checkout URL from `payment.checkout_url` on auth responses.
///
/// Absent when the payment account form was not ready. Never invent a retry —
/// a later login may return it once.
String? paymentCheckoutUrlFrom(Map<dynamic, dynamic> json) {
  final dynamic payment = json['payment'];
  if (payment is! Map) return null;
  final String url = payment['checkout_url']?.toString().trim() ?? '';
  return url.isEmpty ? null : url;
}

/// Supported two-factor authentication methods.
enum TwoFaMethod { email, totp }

TwoFaMethod? twoFaMethodFromName(String? name) {
  if (name == null || name.isEmpty) return null;
  try {
    return TwoFaMethod.values.byName(name);
  } catch (_) {
    return null;
  }
}

/// Simple HTTP result from [AuthApi].
class C2cKitApiResponse {
  const C2cKitApiResponse({
    required this.isOk,
    required this.statusCode,
    this.data,
    this.errorMessage = '',
  });

  final bool isOk;
  final int statusCode;
  final dynamic data;
  final String errorMessage;

  bool get isError => !isOk;
}

sealed class LoginResult {
  const LoginResult();
}

class LoginSuccess extends LoginResult {
  const LoginSuccess(this.tokens, {this.checkoutUrl});
  final AuthTokens tokens;

  /// Stripe payment-account form URL, when the cloud included one.
  final String? checkoutUrl;
}

class LoginRequires2Fa extends LoginResult {
  const LoginRequires2Fa({
    required this.tempToken,
    required this.method,
    this.checkoutUrl,
  });

  final String tempToken;
  final TwoFaMethod method;

  /// Stash only — do not open until after `/2fa/verify` succeeds.
  final String? checkoutUrl;
}

class LoginFailure extends LoginResult {
  const LoginFailure({required this.message, this.statusCode});
  final String message;
  final int? statusCode;
}

sealed class AuthTokensResult {
  const AuthTokensResult();
}

class AuthTokensSuccess extends AuthTokensResult {
  const AuthTokensSuccess(this.tokens, {this.checkoutUrl});
  final AuthTokens tokens;
  final String? checkoutUrl;
}

class AuthTokensFailure extends AuthTokensResult {
  const AuthTokensFailure({required this.message, this.statusCode});
  final String message;
  final int? statusCode;
}

/// One cloud passkey row from `GET /passkeys`.
class C2cPasskey {
  const C2cPasskey({
    required this.passkeyId,
    required this.platform,
    required this.deviceLabel,
    required this.registeredApp,
    required this.createdAt,
  });

  final String passkeyId;
  final String platform;
  final String deviceLabel;
  final String registeredApp;
  final String createdAt;

  factory C2cPasskey.fromJson(Map<String, dynamic> json) {
    return C2cPasskey(
      passkeyId: json['passkey_id']?.toString() ?? '',
      platform: json['platform']?.toString() ?? '',
      deviceLabel: json['device_label']?.toString() ?? '',
      registeredApp: json['registered_app']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

sealed class PasskeyRegisterResult {
  const PasskeyRegisterResult();
}

class PasskeyRegisterSuccess extends PasskeyRegisterResult {
  const PasskeyRegisterSuccess({this.passkey});

  final Map<String, dynamic>? passkey;
}

class PasskeyRegisterCancelled extends PasskeyRegisterResult {
  const PasskeyRegisterCancelled();
}

class PasskeyRegisterFailure extends PasskeyRegisterResult {
  const PasskeyRegisterFailure({required this.message, this.statusCode});

  final String message;
  final int? statusCode;
}

sealed class PasskeyAuthResult {
  const PasskeyAuthResult();
}

class PasskeyAuthSuccess extends PasskeyAuthResult {
  const PasskeyAuthSuccess(this.tokens, {this.checkoutUrl});

  final AuthTokens tokens;
  final String? checkoutUrl;
}

class PasskeyAuthCancelled extends PasskeyAuthResult {
  const PasskeyAuthCancelled();
}

class PasskeyAuthFailure extends PasskeyAuthResult {
  const PasskeyAuthFailure({required this.message, this.statusCode});

  final String message;
  final int? statusCode;
}

sealed class PasskeyListResult {
  const PasskeyListResult();
}

class PasskeyListSuccess extends PasskeyListResult {
  const PasskeyListSuccess(this.passkeys);

  final List<C2cPasskey> passkeys;
}

class PasskeyListFailure extends PasskeyListResult {
  const PasskeyListFailure({required this.message, this.statusCode});

  final String message;
  final int? statusCode;
}

sealed class PasskeyDeleteResult {
  const PasskeyDeleteResult();
}

class PasskeyDeleteSuccess extends PasskeyDeleteResult {
  const PasskeyDeleteSuccess();
}

class PasskeyDeleteFailure extends PasskeyDeleteResult {
  const PasskeyDeleteFailure({required this.message, this.statusCode});

  final String message;
  final int? statusCode;
}
