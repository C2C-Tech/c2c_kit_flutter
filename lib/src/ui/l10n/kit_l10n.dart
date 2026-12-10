import 'package:flutter/material.dart';

import '../../../constants/apps.dart';

/// Built-in English / German copy for kit auth UI and legal screens.
///
/// Host apps may pass a [Locale]; default is German ([defaultLocale]).
/// They do not pass individual string keys. Null locale → German.
class KitL10n {
  KitL10n([Locale? locale]) : locale = locale ?? defaultLocale;

  /// Default UI locale (German).
  static const Locale defaultLocale = Locale('de');

  final Locale locale;

  /// German unless language is explicitly English.
  bool get isGerman => locale.languageCode.toLowerCase() != 'en';

  String _t(String en, String de) => isGerman ? de : en;

  String get continueSignIn => _t('Sign in', 'Anmelden');
  String welcomeTo(String appName) =>
      isGerman ? 'Willkommen bei $appName' : 'Welcome to $appName';
  String welcomeName(String name) =>
      isGerman ? 'Willkommen $name' : 'Welcome $name';
  String get maintenanceGreetingMorning => 'Mahlzeit Meister';
  String get maintenanceGreetingAfternoon => 'Nabend Meister';

  /// Login header title for [app], using optional [displayName] (ppm) and local time (maintenance).
  String loginTitle(C2cApp app, {String? displayName, DateTime? now}) {
    switch (app) {
      case C2cApp.ppm:
        final String? name = displayName?.trim();
        if (name != null && name.isNotEmpty) return welcomeName(name);
        return welcomeTo(app.name);
      case C2cApp.maintenance:
        final int hour = (now ?? DateTime.now()).hour;
        return hour < 12
            ? maintenanceGreetingMorning
            : maintenanceGreetingAfternoon;
      case C2cApp.authenticator:
        return welcomeTo(app.name);
    }
  }

  String get createAccountSubtitle => _t(
    'Fill in your details to create your C2C account.',
    'Geben Sie Ihre Daten ein, um Ihr C2C-Konto zu erstellen.',
  );
  String get personalDetails => _t('Personal details', 'Persönliche Daten');
  String get address => _t('Address', 'Adresse');
  String get accountCredentials => _t('Account', 'Zugangsdaten');
  String get stepCode => _t('Code', 'Code');
  String get email => _t('Email', 'E-Mail');
  String get emailAddress => _t('Email Address', 'E-Mail-Adresse');
  String get password => _t('Password', 'Passwort');
  String get confirmPassword => _t('Confirm Password', 'Passwort bestätigen');
  String get login => _t('Login', 'Anmelden');
  String get continueWithPasskey =>
      _t('Continue with passkey', 'Mit Passkey fortfahren');
  String get passkeyEmailTitle =>
      _t('Sign in with passkey', 'Mit Passkey anmelden');
  String get passkeyEmailBody => _t(
    'Enter the email address for this passkey.',
    'Geben Sie die E-Mail-Adresse für diesen Passkey ein.',
  );
  String get passkeysTitle => _t('Passkeys', 'Passkeys');
  String get passkeysSubtitle => _t(
    'Each device keeps its own passkey. You can use it in every C2C app.',
    'Jedes Gerät speichert einen eigenen Passkey. Er gilt in jeder C2C-App.',
  );
  String get savedPasskeys => _t('Saved passkeys', 'Gespeicherte Passkeys');
  String get noPasskeyOnDevice =>
      _t('No passkey on this device', 'Kein Passkey auf diesem Gerät');
  String get createPasskeyHint => _t(
    'Create a passkey for this device to sign in without your password.',
    'Erstellen Sie einen Passkey für dieses Gerät, um sich ohne Passwort anzumelden.',
  );
  String get passkeyUnavailable => _t(
    'This device cannot create a passkey.',
    'Dieses Gerät kann keinen Passkey erstellen.',
  );
  String get createPasskey => _t('Create passkey', 'Passkey erstellen');
  String get removePasskey => _t('Remove', 'Entfernen');
  String get removePasskeyTitle =>
      _t('Remove this passkey?', 'Diesen Passkey entfernen?');
  String removePasskeyBody(String label) => _t(
    '$label will no longer be able to sign in. Your other devices stay as they are.',
    '$label kann sich danach nicht mehr anmelden. Ihre anderen Geräte bleiben unverändert.',
  );
  String get passkeyAdded => _t('Passkey saved', 'Passkey gespeichert');
  String get passkeyRemoved => _t('Passkey removed', 'Passkey entfernt');
  String registeredIn(String appName) =>
      _t('Registered in $appName', 'Registriert in $appName');
  String addedOn(String date) => _t('Added $date', 'Hinzugefügt am $date');
  String get retry => _t('Try again', 'Erneut versuchen');
  String get passkeyFallbackName => _t('this passkey', 'diesen Passkey');
  String passkeyPlatformLabel(String platform) {
    switch (platform) {
      case 'ios':
        return 'iOS';
      case 'android':
        return 'Android';
      case 'web':
        return _t('Web', 'Web');
      default:
        return platform;
    }
  }

  String get signUp => _t('Sign Up', 'Registrieren');

  /// Maintenance login card title (role picker + credentials).
  String get maintenanceUseAsTitle =>
      _t('Use Handwerker App\nas', 'Handwerker App nutzen\nals');
  String get craftsman => _t('Craftsman', 'Handwerker');
  String get propertyManager => _t('Property Manager', 'Immobilienverwalter');
  String get owner => _t('Owner', 'Eigentümer');
  String get profileSetup => _t('Profile Setup', 'Profil einrichten');
  String get industry => _t('Industry', 'Branche');
  String get qualification => _t('Qualification', 'Qualifikation');
  String get legalForm => _t('Legal form', 'Rechtsform');
  String get soleTrader => _t('Sole Trader', 'Einzelunternehmen');
  String get gbr => 'GbR';
  String get gmbh => 'GmbH';
  String get ug => 'UG';
  String get companyName => _t('Company Name', 'Firmenname');
  String get businessNumber => _t('Business Number', 'Betriebsnummer');
  String get taxNumber => _t('Tax Number', 'Steuernummer');
  String get taxIdDocument =>
      _t('Tax identification number', 'Steueridentifikationsnummer');
  String get landline => _t('Landline', 'Festnetz');
  String get mobilePhone => _t('Mobile', 'Mobiltelefon');
  String get fax => 'FAX';
  String get serviceZoneUpTo => _t('Service zone up to', 'Auftragszone bis');
  String get tradeLicense => _t('Trade license', 'Gewerbeschein');
  String get tradeLicenseRequired => _t(
    'Please upload your trade license',
    'Bitte laden Sie Ihren Gewerbeschein hoch',
  );
  String get uploadCompanyDocuments => _t(
    'Upload your company documents here.',
    'Laden Sie hier Ihre Unternehmensunterlagen hoch.',
  );
  String get employeeCount =>
      _t('Number of employees', 'Anzahl der Mitarbeiter');
  String get website => _t('Website', 'Website');
  String get save => _t('Save', 'Speichern');
  String get phoneNumberRequired =>
      _t('Phone number is required', 'Telefonnummer ist erforderlich');
  String get search => _t('Search', 'Suchen');
  String get signedIn => _t('Signed in', 'Angemeldet');
  String get logOut => _t('Log out', 'Abmelden');
  String get technician => _t('Technician', 'Techniker');
  String get masterCraftsman => _t('Master', 'Meister');
  String get houseNumberShort => _t('No.', 'Nr.');
  String get postalCodeShort => _t('ZIP', 'PLZ');
  String get forgotPassword => _t('Forgot Password?', 'Passwort vergessen?');
  String get name => _t('Name', 'Vorname');
  String get surname => _t('Surname', 'Nachname');
  String get phone => _t('Phone', 'Telefon');
  String get street => _t('Street', 'Straße');
  String get houseNumber => _t('House Number', 'Hausnummer');
  String get city => _t('City', 'Stadt');
  String get postalCode => _t('Postal Code', 'Postleitzahl');
  String get salutation => _t('Salutation', 'Anrede');
  String get mr => _t('Mr.', 'Herr');
  String get ms => _t('Ms.', 'Frau');
  String get birthDate => _t('Birth Date', 'Geburtsdatum');
  String get birthPlace => _t('Birth Place', 'Geburtsort');
  String get createAccount => _t('Create Account', 'Konto erstellen');
  String get alreadyHaveAccount =>
      _t('Already have an account?', 'Bereits ein Konto?');
  String get invalidEmail =>
      _t('Enter a valid email', 'Gültige E-Mail-Adresse eingeben');
  String get passwordTooShort => _t(
    'Password should be at least 8 characters',
    'Das Passwort muss mindestens 8 Zeichen lang sein',
  );
  String get passwordMinEightCharacters =>
      _t('At least 8 characters', 'Mindestens 8 Zeichen');
  String get passwordAtLeastOneUppercase =>
      _t('At least one uppercase letter', 'Mindestens ein Großbuchstabe');
  String get passwordOneUppercase =>
      _t('One uppercase letter', 'Ein Großbuchstabe');
  String get passwordOneSpecialCharacter =>
      _t('One special character', 'Ein Sonderzeichen');
  String get passwordOneSpecialCharacterMin =>
      _t('At least one special character', 'Mindestens ein Sonderzeichen');
  String get passwordsDoNotMatch =>
      _t("Passwords didn't match", 'Passwörter stimmen nicht überein');
  String get twoFactorAuth =>
      _t('Two-Factor Authentication', 'Zwei-Faktor-Authentifizierung');
  String get loginTwoFaTitle =>
      _t('Verify your identity', 'Identität bestätigen');
  String get loginTwoFaTotpSubtitle => _t(
    'Enter the 6-digit code from your authenticator app to continue.',
    'Geben Sie den 6-stelligen Code aus Ihrer Authenticator-App ein, um fortzufahren.',
  );
  String get verify => _t('Verify', 'Verifizieren');
  String get cancel => _t('Cancel', 'Abbrechen');
  String get continueLabel => _t('Continue', 'Weiter');
  String get completeSixDigitCode => _t(
    'Please enter the complete 6-digit code.',
    'Bitte geben Sie den vollständigen 6-stelligen Code ein.',
  );
  String get twoFaChooseMethod => _t('Choose a method', 'Methode wählen');
  String get twoFaChooseMethodSubtitle => _t(
    'Select how you want to receive verification codes.',
    'Wählen Sie, wie Sie Verifizierungscodes erhalten möchten.',
  );
  String get twoFaAuthenticatorApp =>
      _t('Authenticator App', 'Authenticator-App');
  String get twoFaAuthenticatorAppSubtitle => _t(
    'Use an app like Google Authenticator or Authy.',
    'Nutzen Sie eine App wie Google Authenticator oder Authy.',
  );
  String get twoFaEmailMethod => _t('Email', 'E-Mail');
  String get twoFaEmailMethodSubtitle => _t(
    'Receive a verification code by email.',
    'Erhalten Sie einen Verifizierungscode per E-Mail.',
  );
  String get twoFaScanQrTitle => _t('Scan QR code', 'QR-Code scannen');
  String get twoFaScanQrSubtitle => _t(
    'Scan this QR code with your authenticator app, or enter the secret manually.',
    'Scannen Sie diesen QR-Code mit Ihrer Authenticator-App oder geben Sie den Schlüssel manuell ein.',
  );
  String get twoFaManualSecret => _t('Manual entry key', 'Manueller Schlüssel');
  String get twoFaSecretCopied => _t(
    'Secret copied to clipboard',
    'Schlüssel in die Zwischenablage kopiert',
  );
  String get twoFaEnterTotpCodeSubtitle => _t(
    'Enter the 6-digit code from your authenticator app.',
    'Geben Sie den 6-stelligen Code aus Ihrer Authenticator-App ein.',
  );
  String get twoFaDisableTitle => _t(
    'Disable two-factor authentication',
    'Zwei-Faktor-Authentifizierung deaktivieren',
  );
  String twoFaAlreadyEnabledTitle(String method) =>
      _t('2FA is enabled via $method', '2FA ist über $method aktiviert');
  String get twoFaAlreadyEnabledSubtitle => _t(
    'Your account is already protected with two-factor authentication. Do you want to remove it?',
    'Ihr Konto ist bereits mit Zwei-Faktor-Authentifizierung geschützt. Möchten Sie sie entfernen?',
  );
  String get twoFaConfirmDisable =>
      _t('Yes, disable 2FA', 'Ja, 2FA deaktivieren');
  String get twoFaEnabledBadge => _t('Enabled', 'Aktiviert');
  String get twoFaDisableEmailSubtitle => _t(
    'Enter the verification code sent to your email to disable 2FA.',
    'Geben Sie den an Ihre E-Mail gesendeten Code ein, um 2FA zu deaktivieren.',
  );
  String get twoFaDisableTotpSubtitle => _t(
    'Enter the code from your authenticator app to disable 2FA.',
    'Geben Sie den Code aus Ihrer Authenticator-App ein, um 2FA zu deaktivieren.',
  );
  String get twoFaDisable => _t('Disable 2FA', '2FA deaktivieren');
  String get twoFaResendCode => _t('Resend code', 'Code erneut senden');
  String twoFaResendCodeIn(int seconds) =>
      _t('Resend code in ${seconds}s', 'Code erneut senden in ${seconds}s');
  String get twoFaEmailCodeSent =>
      _t('Verification code sent', 'Verifizierungscode gesendet');
  String get twoFaEnabledSuccess => _t(
    'Two-factor authentication enabled',
    'Zwei-Faktor-Authentifizierung aktiviert',
  );
  String get twoFaDisabledSuccess => _t(
    'Two-factor authentication disabled',
    'Zwei-Faktor-Authentifizierung deaktiviert',
  );
  String get somethingWentWrong =>
      _t('Something went wrong', 'Etwas ist schiefgelaufen');
  String get codeVerification => _t('Code Verification', 'Code Verifizierung');
  String get emailVerification =>
      _t('Email Verification', 'E-Mail-Verifizierung');
  String get completeVerification =>
      _t('Complete Verification', 'Verifizierung abschließen');
  String get initializationFailed => _t(
    'Registration could not be started.',
    'Registrierung konnte nicht gestartet werden.',
  );

  // Forgot / Reset password
  String get resetPassword => _t('Reset Password', 'Passwort zurücksetzen');
  String get newPassword => _t('New Password', 'Neues Passwort');
  String get confirmNewPassword =>
      _t('Confirm New Password', 'Neues Passwort bestätigen');
  String get sendCode => _t('Send Code', 'Code senden');
  String get verifyCode => _t('Verify Code', 'Code verifizieren');
  String get forgotPasswordTitle => _t('Forgot Password', 'Passwort vergessen');
  String get forgotPasswordSubtitle => _t(
    'Enter your email address and we will send you a verification code.',
    'Geben Sie Ihre E-Mail-Adresse ein und wir senden Ihnen einen Verifizierungscode.',
  );
  String get codeSent =>
      _t('Verification code sent', 'Verifizierungscode gesendet');
  String get codeVerified =>
      _t('Code verified successfully', 'Code erfolgreich verifiziert');
  String get passwordResetSuccess =>
      _t('Password reset successfully', 'Passwort erfolgreich zurückgesetzt');
  String get backToLogin => _t('Back to Login', 'Zurück zur Anmeldung');

  /// Short labels for inline legal links on auth screens.
  String get termsShort => _t('Terms & Conditions', 'AGB');
  String get privacyShort => _t('Privacy Policy', 'Datenschutzrichtlinie');

  /// Sign-up legal consent section.
  String get legalSectionTitle => _t('Legal', 'Rechtliches');
  String get legalConsentTapToRead =>
      _t('Tap to read', 'Tippen zum Lesen');
  String get legalConsentTapToAccept =>
      _t('Tap the checkbox to accept', 'Tippen Sie auf das Kästchen zum Akzeptieren');
  String get legalConsentAccepted => _t('Accepted', 'Akzeptiert');
  String get legalConsentRequiredTitle =>
      _t('Agreements required', 'Zustimmung erforderlich');
  String get legalConsentRequiredBody => _t(
    'Please read and accept the Terms & Conditions and Privacy Policy to continue.',
    'Bitte lesen und akzeptieren Sie die AGB und die Datenschutzrichtlinie, um fortzufahren.',
  );
  String get verstanden => _t('OK', 'Verstanden');

  /// Legal document screen chrome (body lives in assets/legal/*.txt).
  String get privacyPolicy => _t('Privacy Policy', 'Datenschutzrichtlinie');
  String get termsAndConditions =>
      _t('Terms and Conditions', 'Allgemeine Geschäftsbedingungen');
  String get privacyMasthead =>
      _t('C2C Tech · Immoverwaltung', 'C2C Tech · Immoverwaltung');
  String get termsMasthead =>
      _t('C2C Cloud Portfolio', 'C2C Cloud Portfolio');

  String fieldRequired(String field) =>
      isGerman ? 'Bitte $field eingeben' : 'Please enter $field';

  String loginTwoFaEmailSubtitle(String email) => isGerman
      ? 'Geben Sie den 6-stelligen Code ein, der an $email gesendet wurde, um fortzufahren.'
      : 'Enter the 6-digit code sent to $email to continue.';

  String enterEmailCodeSubtitle(String email) => isGerman
      ? 'Ein Code wurde an $email gesendet. Bitte geben Sie ihn unten ein.'
      : 'A code was sent to $email. Please enter it below.';

  String emailVerificationMessage(String email) => isGerman
      ? 'Wir haben einen 6-stelligen Code an $email gesendet. Bitte geben Sie ihn unten ein.'
      : 'We sent a 6-digit code to $email. Please enter it below.';
}
