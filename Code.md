# Maintenance App — Profile Setup for Cloud Kit (`c2c_kit_flutter`)

This document packages everything the **maintenance** Flutter app currently does for
**role selection + profile setup + registration completion**, so Cloud Kit can own the
same flow end-to-end (UI + orchestration). The maintenance backend remains the source of
truth for `/register` and service-document uploads.

**App:** `C2cApp.maintenance`  
**Backend base URL:** `https://servermaintenance.vercel.app`  
**Kit package already used:** `c2c_kit_flutter` (`C2cSignUpView`, `KitLegalConsent`, `otpCodeHASH`, `AuthTokens`, `UserCloudModel`)

---

## 1. Current end-to-end flow

```
C2cSignUpView (kit) 
  onSuccess(tokens, body)
    → save tokens + email locally
    → showRoleSelectionDialog(body)          // maintenance UI today
        → ProfileSetupScreen(role, body)     // maintenance UI today
            → validate form + KitLegalConsent.bothAccepted
            → POST /register  { ...body, ...profileFields, code: otpCodeHASH }
            → (worker) upload company PDFs via MediaType.services
            → getInitialRoute()
            → worker → payment; others → home
```

Also: if login/`get_user_data` returns **405**, cloud user is fetched via
`C2cKitAuthApi.getCloudUserData` and `userCloudModel.toSignUpJson()` is used as the
same `body` for role selection / profile setup.

---

## 2. API routes (maintenance backend)

All app API calls use `POST` with JSON body and headers:

```
Content-Type: application/json
Accept: application/json
Authorization: Bearer <access_token>   // when logged in
Reference-Token: <landlord_id>         // only for manager acting as landlord
```

### Auth / registration

| Method | Path | Purpose | Body (high level) |
|--------|------|---------|-------------------|
| POST | `/initializeregistration` | Start signup (legacy; kit signup may replace) | `{ "email": string }` |
| POST | `/verify_code` | OTP verify (password-reset style) | `{ "email", "code" }` |
| POST | `/register` | **Complete profile setup / create app user** | see §3 |
| POST | `/get_user_data` | Load profile after auth | `{}` |
| POST | `/update_profile` | Edit profile later | `{ "parameters": { ...fields } }` |
| POST | `/login` | Login | `{ "email", "password" }` |
| POST | `/refresh` | Refresh access token | `{ "refresh_token" }` |
| POST | `/forgotpwd` | Forgot password | `{ "email" }` |
| POST | `/resetpwd` | Reset password | `{ "email", "otp", "password" }` |
| POST | `/delete_user` | Delete account | `{}` |
| POST | `/register_device` | FCM | `{ "fcm_token", "platform"? }` |
| POST | `/unregister_device` | FCM | `{ "fcm_token" }` |
| POST | `/add_session_for_payment` | Stripe session (workers after register) | `{}` |
| POST | `/add_bank_information` | Confirm bank | `{ "reason": "no" }` |

### Company / service documents (worker)

`MediaType.services` → `downloadUrlKey = "services"`, object key `user_id`.

| Method | Path | Body |
|--------|------|------|
| POST | `/services/get_upload_url` | `{ filename, file_type, size, user_id }` |
| PUT | `<presigned upload_url>` | raw bytes, header `Content-Type: <mime>` |
| POST | `/services/confirm_upload` | `{ filename, size, media_type, s3_key, user_id }` |
| POST | `/services/get_download_url` | `{ s3_key, filename }` |
| POST | `/services/delete_media` | `{ s3_key }` |

**Note today:** during registration, `objectId` / `user_id` is sent as `""` and uploads
run in parallel with `/register`. Trade license is required in UI; tax-ID PDF is optional.
Upload order: tax-ID first, trade license last (in case backend keeps only one file).

---

## 3. `POST /register` payload contract

Merged object:

```json
{
  "...": "fields from kit signup body / UserCloudModel.toSignUpJson()",
  "profession": ["electrician", "..."],
  "qualification": "technician|master|null",
  "company_name": "string",
  "legal_form": "localized label string (Sole trader / GbR / GmbH / UG)",
  "employee_count": "string number",
  "company_number": "string (only if employee_count > 0 for worker/manager)",
  "tax_number": "string",
  "website_url": "string",
  "role": "worker|manager|landlord",
  "contact_email": "string",
  "phone": "national digits only (worker landline)",
  "mobile_phone": "+<dial><digits> (worker mobile)",
  "fax": "national digits only (worker)",
  "street": "string (worker)",
  "house_number": "string (worker)",
  "postal_code": "string (worker)",
  "city": "string (worker)",
  "opening_hours": "JSON string of OpeningHourModel or {}",
  "zones": "JSON string of [{ z_postcode, z_city, z_range }]",
  "code": "<otpCodeHASH from kit>"
}
```

### Role-specific UI fields (what the screen collects)

**Worker (Handwerker)** — field order in UI:
1. Branche (`profession[]`) — searchable multi-select niches  
2. Qualifikation  
3. Rechtsform (`legal_form`)  
4. Firmenname  
5. Straße, Hausnummer, PLZ, Stadt  
6. Mobiltelefon (country code + grouped digits)  
7. Festnetz (no country code, grouped digits)  
8. Fax (same as Festnetz, optional)  
9. E-Mail, Website  
10. Auftragszone bis (`z_range`: 5/10/20/50/100 km) — uses same PLZ/Stadt  
11. Employee count, Betriebsnummer (if employees > 0), Steuernummer  
12. Upload: **Gewerbeschein** (required PDF), **Steueridentifikationsnummer** (optional PDF)  
13. `KitLegalConsent`

**Manager:** company name, legal form, employee count, business number (if employees), tax number, contact email, website, legal consent.

**Landlord:** contact email only + legal consent.

Opening-hours UI was removed from the worker form, but the register payload still sends
`opening_hours` from the in-memory defaults (Mon–Fri 09:00–17:00) unless you change that.

---

## 4. Enums Cloud Kit must know

### `UserRole`
- `worker` → Handwerker / service provider  
- `manager` → Immobilienverwalter  
- `landlord` → Eigentümer  

### `WorkerNiche.id` values
`roofer`, `facade_builder`, `electrician`, `plumber`, `heating_builder`, `painter`,
`floor_layer`, `tiler`, `drywall_builder`, `mason`, `window_builder`, `door_builder`,
`locksmith_metalworker`, `landscaping`, `building_cleaning`, `pest_control`,
`mold_water_damage`, `caretaker_service`, `assessor_expert`

### `WorkerQualification.id`
`technician`, `master`

### Zone ranges
`5`, `10`, `20`, `50`, `100` (km)

### Legal form labels (localized strings sent as-is today)
DE: Einzelunternehmen / GbR / GmbH / UG (from locale keys `soleTrader`, `gbr`, `gmbh`, `ug`)

---

## 5. What Cloud Kit already owns vs what maintenance still owns

| Piece | Owner today |
|-------|-------------|
| Sign-up UI (`C2cSignUpView`) | Kit |
| Legal consent widget (`KitLegalConsent`) + `otpCodeHASH` | Kit |
| Role selection dialog | Maintenance |
| Profile setup form + phone/document UX | Maintenance |
| `POST /register` + media upload | Maintenance providers → maintenance backend |
| Post-register routing (payment / home) | Maintenance |

**Goal for Cloud Kit:** absorb role selection + profile setup UI (and ideally call the
same maintenance routes, or expose a kit API that the app wires to these routes).

---

## 6. Related locale strings (DE/EN) used by setup

```dart
LocaleItem(
    key: LocaleKey.profileSetup,
    en: 'Profile Setup',
    de: 'Profil einrichten',
  ),
LocaleItem(
    key: LocaleKey.selectYourRole,
    en: 'Use Handwerker App\nas',
    de: 'Handwerker App nutzen\nals',
  ),
LocaleItem(key: LocaleKey.serviceProvider, en: 'Craftsman', de: 'Handwerker'),
LocaleItem(
    key: LocaleKey.propertyManager,
    en: 'Property Manager',
    de: 'Immobilienverwalter',
  ),
LocaleItem(key: LocaleKey.landlord, en: 'Owner', de: 'Eigentümer'),
LocaleItem(key: LocaleKey.niche, en: 'Industry', de: 'Branche'),
LocaleItem(
    key: LocaleKey.qualification,
    en: 'Qualification',
    de: 'Qualifikation',
  ),
LocaleItem(
    key: LocaleKey.selectLegalEntity,
    en: 'Select legal entity',
    de: 'Rechtsform auswählen',
  ),
LocaleItem(
    key: LocaleKey.soleTrader,
    en: 'Sole Trader',
    de: 'Einzelunternehmen',
  ),
LocaleItem(key: LocaleKey.gbr, en: 'GbR', de: 'GbR'),
LocaleItem(key: LocaleKey.gmbh, en: 'GmbH', de: 'GmbH'),
LocaleItem(key: LocaleKey.ug, en: 'Ug', de: 'UG'),
LocaleItem(key: LocaleKey.companyName, en: 'Company Name', de: 'Firmenname'),
LocaleItem(
    key: LocaleKey.businessNumber,
    en: 'Business Number',
    de: 'Betriebsnummer',
  ),
LocaleItem(key: LocaleKey.taxNumber, en: 'Tax Number', de: 'Steuernummer'),
LocaleItem(
    key: LocaleKey.taxNumberHint,
    en: 'Tax identification number',
    de: 'Steueridentifikationsnummer',
  ),
LocaleItem(key: LocaleKey.landline, en: 'Landline', de: 'Festnetz'),
LocaleItem(key: LocaleKey.mobilePhone, en: 'Mobile', de: 'Mobiltelefon'),
LocaleItem(key: LocaleKey.fax, en: 'FAX', de: 'FAX'),
LocaleItem(key: LocaleKey.email, en: 'Email', de: 'E-Mail'),
LocaleItem(key: LocaleKey.street, en: 'Street', de: 'Straße'),
LocaleItem(key: LocaleKey.houseNumber, en: 'House Number', de: 'Hausnummer'),
LocaleItem(key: LocaleKey.city, en: 'City', de: 'Stadt'),
LocaleItem(
    key: LocaleKey.range,
    en: 'Service zone up to',
    de: 'Auftragszone bis',
  ),
LocaleItem(
    key: LocaleKey.tradeLicense,
    en: 'Trade license',
    de: 'Gewerbeschein',
  ),
LocaleItem(
    key: LocaleKey.tradeLicenseRequired,
    en: 'Please upload your trade license',
    de: 'Bitte laden Sie Ihren Gewerbeschein hoch',
  ),
LocaleItem(
    key: LocaleKey.uploadCompanyDocuments,
    en: 'Upload your company documents here.',
    de: 'Laden Sie hier Ihre Unternehmensunterlagen hoch.',
  ),
LocaleItem(
    key: LocaleKey.serviceDocument,
    en: 'Company documents',
    de: 'Unternehmensunterlagen',
  ),
LocaleItem(
    key: LocaleKey.pickPdfDocument,
    en: 'Select company documents',
    de: 'Unternehmensunterlagen auswählen',
  ),
LocaleItem(key: LocaleKey.continue_, en: 'Continue', de: 'Weiter'),
LocaleItem(key: LocaleKey.error, en: 'Error', de: 'Fehler'),
LocaleItem(
    key: LocaleKey.enterField,
    en: 'Please enter @field',
    de: 'Bitte @field eingeben',
  ),
LocaleItem(
    key: LocaleKey.phoneNumberRequired,
    en: 'Phone number is required',
    de: 'Telefonnummer ist erforderlich',
  ),
```

---

## 7. Full source files

Copy-pasteable snapshot from the maintenance Flutter repo.

### `lib/screens/auth/profile_setup_screen.dart`

```dart
import 'dart:convert';

import 'package:c2c_kit_flutter/c2c_kit_flutter.dart'
    show KitLegalConsent, KitLegalConsentState, otpCodeHASH;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:maintenance_application_flutter/constants/colors.dart';
import 'package:maintenance_application_flutter/constants/data.dart';
import 'package:maintenance_application_flutter/constants/dimensions.dart';
import 'package:maintenance_application_flutter/controllers/auth_controller.dart';
import 'package:maintenance_application_flutter/localization/locale_keys.dart';
import 'package:maintenance_application_flutter/models/opening_hour_model.dart';
import 'package:maintenance_application_flutter/models/response_model.dart';
import 'package:maintenance_application_flutter/models/user_model.dart';
import 'package:maintenance_application_flutter/providers/auth_provider.dart';
import 'package:maintenance_application_flutter/providers/media_provider.dart';
import 'package:maintenance_application_flutter/routes/app_pages.dart';
import 'package:maintenance_application_flutter/routes/app_routes.dart';
import 'package:maintenance_application_flutter/utils/initial_utils.dart';
import 'package:maintenance_application_flutter/widgets/common_appbar.dart';
import 'package:maintenance_application_flutter/widgets/phone_number_field.dart';
import 'package:maintenance_application_flutter/widgets/show_loading.dart';
import 'package:maintenance_application_flutter/widgets/snackbar.dart';

class _OpeningHourRangeInput {
  final TextEditingController startController;
  final TextEditingController endController;

  _OpeningHourRangeInput({required String start, required String end})
    : startController = TextEditingController(text: start),
      endController = TextEditingController(text: end);

  void dispose() {
    startController.dispose();
    endController.dispose();
  }
}

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({
    super.key,
    required this.role,
    required this.userDataForRegistration,
  });

  final UserRole role;
  final Map<String, dynamic> userDataForRegistration;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _qualificationController = TextEditingController(
    text: kDebugMode ? "MBBS" : "",
  );
  final _companyNameController = TextEditingController(
    text: kDebugMode ? "Company" : "",
  );
  final _employeeCountController = TextEditingController(
    text: kDebugMode ? "10" : "",
  );
  final _businessNumberController = TextEditingController(
    text: kDebugMode ? "123456" : "",
  );
  final _taxNumberController = TextEditingController(
    text: kDebugMode ? "123456" : "",
  );
  final _contactEmailController = TextEditingController(
    text: kDebugMode ? "abc@c2c.com" : "",
  );
  String _phoneNumber = kDebugMode ? '2111234567' : '';
  String _mobileNumber = kDebugMode ? '+491701234567' : '';
  final _websiteController = TextEditingController(
    text: kDebugMode ? "https://company.com" : "",
  );
  String _faxNumber = kDebugMode ? '3012345678' : '';

  final Set<WorkerNiche> _selectedNiches = kDebugMode
      ? {WorkerNiche.electrician}
      : {};
  final TextEditingController _nicheSearchController = TextEditingController();
  final FocusNode _nicheFocusNode = FocusNode();
  PlatformFile? _tradeLicenseFile;
  PlatformFile? _taxIdFile;

  final Map<OpeningHourDay, bool> _openingDayEnabled = {
    for (final day in OpeningHourDay.values)
      day: day.index < OpeningHourDay.saturday.index,
  };
  final Map<OpeningHourDay, List<_OpeningHourRangeInput>> _openingHourRanges = {
    for (final day in OpeningHourDay.values)
      day: day.index < OpeningHourDay.saturday.index
          ? [_OpeningHourRangeInput(start: '09:00', end: '17:00')]
          : [],
  };

  // Address + operational zone inputs (worker)
  final _streetController = TextEditingController(
    text: kDebugMode ? "Musterstraße" : "",
  );
  final _houseNumberController = TextEditingController(
    text: kDebugMode ? "12" : "",
  );
  final _zonePostcodeController = TextEditingController(
    text: kDebugMode ? "41236" : "",
  );
  final _zoneCityController = TextEditingController(
    text: kDebugMode ? "Berlin" : "",
  );

  String _selectedZoneRange = '50';

  final GlobalKey<KitLegalConsentState> _legalConsentKey =
      GlobalKey<KitLegalConsentState>();
  String _legalEntity = '';
  bool isLoading = false;

  bool get _isLandlord => widget.role == UserRole.landlord;
  bool get _isManager => widget.role == UserRole.manager;
  bool get _isWorker => widget.role == UserRole.worker;

  bool _shouldShowBusinessNumber() {
    if (!(_isManager || _isWorker)) return true;

    final text = _employeeCountController.text.trim();
    if (text.isEmpty) return false;

    final count = int.tryParse(text);
    return count != null && count > 0;
  }

  void _onEmployeeCountChanged(String _) {
    if ((_isManager || _isWorker) && !_shouldShowBusinessNumber()) {
      _businessNumberController.clear();
    }
    setState(() {});
  }

  List<String> get _legalEntities => [
    LocaleKey.soleTrader.tr,
    LocaleKey.gbr.tr,
    LocaleKey.gmbh.tr,
    LocaleKey.ug.tr,
  ];

  String get _screenTitle => LocaleKey.profileSetup.tr;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    _qualificationController.dispose();
    _companyNameController.dispose();
    _employeeCountController.dispose();
    _businessNumberController.dispose();
    _taxNumberController.dispose();
    _contactEmailController.dispose();
    _websiteController.dispose();
    _nicheSearchController.dispose();
    _nicheFocusNode.dispose();
    for (final ranges in _openingHourRanges.values) {
      for (final range in ranges) {
        range.dispose();
      }
    }

    // Address + operational zones controllers (worker)
    _streetController.dispose();
    _houseNumberController.dispose();
    _zonePostcodeController.dispose();
    _zoneCityController.dispose();

    super.dispose();
  }

  Map<String, dynamic> _profileFields() {
    return {
      "profession": _isWorker
          ? _selectedNiches.map((niche) => niche.id).toList()
          : [],
      "qualification": WorkerQualification.fromId(
        _qualificationController.text.trim(),
      )?.id,
      "company_name": _companyNameController.text.trim(),
      "legal_form": _legalEntity.trim(),
      "employee_count": _employeeCountController.text.trim(),
      "company_number": _shouldShowBusinessNumber()
          ? _businessNumberController.text.trim()
          : "",
      "tax_number": _taxNumberController.text.trim(),
      "website_url": _websiteController.text.trim(),
      "role": widget.role.name,
      "contact_email": _contactEmailController.text.trim(),
      "phone": _isWorker ? _phoneNumber.trim() : "",
      "mobile_phone": _isWorker ? _mobileNumber.trim() : "",
      "fax": _isWorker ? _faxNumber.trim() : "",
      if (_isWorker) ...{
        "street": _streetController.text.trim(),
        "house_number": _houseNumberController.text.trim(),
        "postal_code": _zonePostcodeController.text.trim(),
        "city": _zoneCityController.text.trim(),
      },
      "opening_hours": _isWorker
          ? jsonEncode(_buildOpeningHoursModel().toJson())
          : jsonEncode({}),
      "zones": jsonEncode(
        _isWorker
            ? [
                {
                  "z_postcode": _zonePostcodeController.text.trim(),
                  "z_city": _zoneCityController.text.trim(),
                  "z_range": _selectedZoneRange.trim(),
                },
              ]
            : [],
      ),
    };
  }

  Future<void> _onSave() async {
    if (!_formKey.currentState!.validate()) return;
    final consent = _legalConsentKey.currentState;
    if (consent == null || !consent.bothAccepted) {
      await consent?.showRequiredDialog(context);
      return;
    }

    setState(() => isLoading = true);
    showLoading();

    try {
      final body = {
        ...widget.userDataForRegistration,
        ..._profileFields(),
        'code': otpCodeHASH,
      };

      // Tax ID first, trade license last, so the (required) trade license is
      // the document that ends up stored if the backend keeps only one file.
      Future<void> uploadDocuments() async {
        for (final file in [_taxIdFile, _tradeLicenseFile]) {
          if (file == null) continue;
          await uploadMedia(
            file: file,
            objectId: "",
            mediaType: MediaType.services,
            isShowLoading: false,
          );
        }
      }

      final futures = <Future<dynamic>>[
        registerUser(body),
        if (_isWorker) uploadDocuments(),
      ];

      final results = await Future.wait(futures);
      final ResponseModel registerResponse = results.first as ResponseModel;

      if (registerResponse.isError) {
        dismissLoadingWidget();
        showSnackBar(registerResponse.errorMessage, title: LocaleKey.error.tr);
        return;
      }

      await getInitialRoute();
      dismissLoadingWidget();

      final currentUser = authUser;
      if (currentUser?.role == UserRole.worker) {
        Get.offAllNamed(AppRoutes.payment);
      } else {
        Get.offAllNamed(getHomeRoute ?? AppRoutes.login);
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verticalPadding = AppDimensions.contentPadding(context) * 1.3;
    final horizontalPadding =
        (AppDimensions.isMobile(context)
            ? AppDimensions.spacing24
            : AppDimensions.spacing16) *
        1.3;
    final contentMaxWidth = AppDimensions.maxScreenContentWidth(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: CommonAppBar(title: _screenTitle),
      body: SafeArea(
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      if (_isWorker || _isManager)
                        ..._buildWorkerManagerFields(),
                      if (_isLandlord)
                        _buildCustomTextField(
                          controller: _contactEmailController,
                          label: LocaleKey.email.tr,
                          icon: Icons.email_outlined,
                          inputType: TextInputType.emailAddress,
                        ),

                      const SizedBox(height: 24),
                      KitLegalConsent(
                        key: _legalConsentKey,
                        locale: Get.locale ?? const Locale('de'),
                      ),

                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                          onPressed: _onSave,
                          child: isLoading
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                )
                              : Text(
                                  LocaleKey.saveChanges.tr,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildWorkerManagerFields() {
    if (_isWorker) {
      return [
        _buildNicheDropdown(),
        const SizedBox(height: 16),
        _buildQualificationDropdown(),
        const SizedBox(height: 16),
        _buildLegalEntityDropdown(),
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _companyNameController,
          label: LocaleKey.companyName.tr,
          icon: Icons.business,
        ),
        _buildWorkerAddressSection(),
        _buildCompanyContactSection(),
        const SizedBox(height: 16),
        _buildZoneRangeDropdown(),
        _buildCompanyDetailsSection(),
        _buildWorkerServicesSection(),
      ];
    }

    return [_buildCompanyInformationSection(), _buildCompanyContactSection()];
  }

  Widget _buildCompanyInformationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _companyNameController,
          label: LocaleKey.companyName.tr,
          icon: Icons.business,
        ),
        const SizedBox(height: 16),
        _buildLegalEntityDropdown(),
        _buildCompanyDetailsSection(),
      ],
    );
  }

  Widget _buildCompanyDetailsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _employeeCountController,
          label: LocaleKey.numberOfEmployees.tr,
          icon: Icons.people_outline,
          isNumber: true,
          onChanged: _onEmployeeCountChanged,
        ),
        if (_shouldShowBusinessNumber()) ...[
          const SizedBox(height: 16),
          _buildCustomTextField(
            controller: _businessNumberController,
            label: LocaleKey.businessNumber.tr,
            icon: Icons.numbers,
          ),
        ],
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _taxNumberController,
          label: LocaleKey.taxNumber.tr,
          icon: Icons.receipt_long_outlined,
        ),
      ],
    );
  }

  Widget _buildWorkerServicesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          LocaleKey.uploadCompanyDocuments.tr,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        _buildDocumentPicker(
          label: LocaleKey.tradeLicense.tr,
          file: _tradeLicenseFile,
          onPicked: (file) => _tradeLicenseFile = file,
          required: true,
        ),
        const SizedBox(height: 16),
        _buildDocumentPicker(
          label: LocaleKey.taxNumberHint.tr,
          file: _taxIdFile,
          onPicked: (file) => _taxIdFile = file,
        ),
      ],
    );
  }

  Widget _buildCompanyContactSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isWorker) ...[
          const SizedBox(height: 16),
          PhoneNumberField(
            label: LocaleKey.mobilePhone.tr,
            icon: Icons.smartphone_outlined,
            initialCountryIso2: 'DE',
            initialNationalNumber: kDebugMode ? '1701234567' : '',
            onChanged: (value) => _mobileNumber = value,
          ),
          const SizedBox(height: 16),
          PhoneNumberField(
            label: LocaleKey.landline.tr,
            showCountryCode: false,
            initialNationalNumber: kDebugMode ? '2111234567' : '',
            onChanged: (value) => _phoneNumber = value,
          ),
          const SizedBox(height: 16),
          PhoneNumberField(
            label: LocaleKey.fax.tr,
            icon: Icons.print_outlined,
            showCountryCode: false,
            initialNationalNumber: kDebugMode ? '3012345678' : '',
            validator: (_) => null,
            onChanged: (value) => _faxNumber = value,
          ),
        ],
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _contactEmailController,
          label: LocaleKey.email.tr,
          icon: Icons.email_outlined,
          inputType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _websiteController,
          label: LocaleKey.websiteLink.tr,
          icon: Icons.language_outlined,
          inputType: TextInputType.url,
        ),
      ],
    );
  }

  Widget _buildOpeningTimesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        ...OpeningHourDay.values.map(_buildOpeningDayRow),
      ],
    );
  }

  Widget _buildWorkerAddressSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _streetController,
          label: LocaleKey.street.tr,
          icon: Icons.signpost_outlined,
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: _buildCustomTextField(
                controller: _houseNumberController,
                label: LocaleKey.houseNumberShort.tr,
                icon: Icons.numbers,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: _buildCustomTextField(
                controller: _zonePostcodeController,
                label: LocaleKey.postalCodeShort.tr,
                icon: Icons.location_on_outlined,
                isNumber: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildCustomTextField(
          controller: _zoneCityController,
          label: LocaleKey.city.tr,
          icon: Icons.location_city_outlined,
        ),
      ],
    );
  }

  Widget _buildLegalEntityDropdown() {
    return DropdownButtonFormField<String>(
      decoration: _inputDecoration(LocaleKey.legalEntity.tr, Icons.business),
      initialValue: _legalEntity.isEmpty ? null : _legalEntity,
      dropdownColor: Colors.white,
      icon: const Icon(Icons.arrow_drop_down),
      onChanged: (value) => setState(() => _legalEntity = value ?? ''),
      items: _legalEntities
          .map((type) => DropdownMenuItem(value: type, child: Text(type)))
          .toList(),
    );
  }

  List<WorkerNiche> get _sortedNiches {
    final niches = WorkerNiche.values.toList()
      ..sort(
        (a, b) => _localizedTitle(a.titleEn, a.titleDe).toLowerCase().compareTo(
          _localizedTitle(b.titleEn, b.titleDe).toLowerCase(),
        ),
      );
    return niches;
  }

  List<WorkerNiche> _filteredNiches(String query) {
    final normalized = query.trim().toLowerCase();
    return _sortedNiches.where((niche) {
      if (_selectedNiches.contains(niche)) return false;
      if (normalized.isEmpty) return true;
      final title = _localizedTitle(niche.titleEn, niche.titleDe).toLowerCase();
      return title.contains(normalized);
    }).toList();
  }

  void _toggleNiche(WorkerNiche niche, FormFieldState<Set<WorkerNiche>> field) {
    setState(() {
      if (_selectedNiches.contains(niche)) {
        _selectedNiches.remove(niche);
      } else {
        _selectedNiches.add(niche);
      }
      field.didChange(Set<WorkerNiche>.from(_selectedNiches));
      _nicheSearchController.clear();
    });
  }

  Widget _buildSelectedNicheChips(FormFieldState<Set<WorkerNiche>> field) {
    final selected = _sortedNiches
        .where((niche) => _selectedNiches.contains(niche))
        .toList();
    if (selected.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppDimensions.spacing12),
      child: Wrap(
        spacing: AppDimensions.spacing8,
        runSpacing: AppDimensions.spacing8,
        children: selected.map((niche) {
          final label = _localizedTitle(niche.titleEn, niche.titleDe);
          return InputChip(
            avatar: Icon(niche.icon, size: 16, color: AppColors.primary),
            label: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            backgroundColor: AppColors.chipBackground,
            side: const BorderSide(color: AppColors.border),
            deleteIconColor: AppColors.textSecondary,
            onDeleted: () => _toggleNiche(niche, field),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNicheDropdown() {
    return FormField<Set<WorkerNiche>>(
      initialValue: _selectedNiches,
      validator: (_) {
        if (_selectedNiches.isEmpty) {
          return LocaleKey.enterField.trParams({'field': LocaleKey.niche.tr});
        }
        return null;
      },
      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RawAutocomplete<WorkerNiche>(
              textEditingController: _nicheSearchController,
              focusNode: _nicheFocusNode,
              displayStringForOption: (niche) =>
                  _localizedTitle(niche.titleEn, niche.titleDe),
              optionsBuilder: (textEditingValue) {
                return _filteredNiches(textEditingValue.text);
              },
              onSelected: (niche) => _toggleNiche(niche, field),
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Poppins',
                      ),
                      decoration:
                          _inputDecoration(
                            LocaleKey.niche.tr,
                            Icons.work_outline,
                          ).copyWith(
                            errorText: field.errorText,
                            suffixIcon: const Icon(Icons.search),
                          ),
                      onSubmitted: (_) => onFieldSubmitted(),
                    );
                  },
              optionsViewBuilder: (context, onSelected, options) {
                final optionList = options.toList();
                if (optionList.isEmpty) {
                  return const SizedBox.shrink();
                }

                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4,
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxHeight: 240,
                        minWidth: 280,
                      ),
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: optionList.length,
                        itemBuilder: (context, index) {
                          final niche = optionList[index];
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              niche.icon,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            title: Text(
                              _localizedTitle(niche.titleEn, niche.titleDe),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            onTap: () => onSelected(niche),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            _buildSelectedNicheChips(field),
          ],
        );
      },
    );
  }

  Widget _buildQualificationDropdown() {
    final currentValue = _qualificationController.text.trim();
    final initialValue =
        WorkerQualification.fromId(currentValue)?.id ??
        WorkerQualification.technician.id;

    if (_qualificationController.text != initialValue) {
      _qualificationController.text = initialValue;
    }

    return DropdownButtonFormField<String>(
      decoration: _inputDecoration(
        LocaleKey.qualification.tr,
        Icons.school_outlined,
      ),
      initialValue: initialValue,
      dropdownColor: Colors.white,
      icon: const Icon(Icons.arrow_drop_down),
      onChanged: (value) {
        setState(() {
          _qualificationController.text =
              value ?? WorkerQualification.technician.id;
        });
      },
      items: WorkerQualification.values
          .map(
            (qualification) => DropdownMenuItem(
              value: qualification.id,
              child: Row(
                children: [
                  Icon(qualification.icon, size: 18, color: AppColors.blue),
                  const SizedBox(width: 8),
                  Text(
                    _localizedTitle(
                      qualification.titleEn,
                      qualification.titleDe,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildZoneRangeDropdown() {
    const ranges = ['5', '10', '20', '50', '100', '150', '200', '250', '300'];

    return DropdownButtonFormField<String>(
      decoration: _inputDecoration(
        LocaleKey.range.tr,
        Icons.location_searching_outlined,
      ),
      dropdownColor: Colors.white,
      initialValue: _selectedZoneRange,
      items: ranges
          .map(
            (range) => DropdownMenuItem(
              value: range,
              child: Row(
                children: [
                  const Icon(
                    Icons.brightness_1,
                    size: 10,
                    color: AppColors.blue,
                  ),
                  const SizedBox(width: 8),
                  Text(range),
                  const SizedBox(width: 4),
                  const Text(
                    'km',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.blue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
      onChanged: (val) {
        setState(() => _selectedZoneRange = val ?? '50');
      },
    );
  }

  Future<PlatformFile?> _pickPdf() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: false,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return null;
    return result.files.single;
  }

  Widget _buildDocumentPicker({
    required String label,
    required PlatformFile? file,
    required void Function(PlatformFile file) onPicked,
    bool required = false,
  }) {
    return FormField<PlatformFile>(
      initialValue: file,
      validator: required
          ? (_) => file == null ? LocaleKey.tradeLicenseRequired.tr : null
          : null,
      builder: (field) {
        return InkWell(
          onTap: () async {
            final picked = await _pickPdf();
            if (picked == null) return;
            setState(() => onPicked(picked));
            field.didChange(picked);
          },
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            isEmpty: file == null,
            decoration: _inputDecoration(
              label,
              Icons.picture_as_pdf_outlined,
            ).copyWith(errorText: field.errorText),
            child: file != null
                ? Text(
                    file.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Poppins',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : const SizedBox(height: 24),
          ),
        );
      },
    );
  }

  Widget _buildCompactTimeField({
    required TextEditingController controller,
    required VoidCallback onTap,
    String? Function(String?)? validator,
  }) {
    return SizedBox(
      width: 84,
      child: TextFormField(
        controller: controller,
        readOnly: true,
        onTap: onTap,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          fontFamily: 'Poppins',
          color: AppColors.textPrimary,
        ),
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: AppColors.chipBackground,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 10,
            horizontal: 8,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.red.shade400, width: 1),
          ),
          errorStyle: TextStyle(
            fontSize: 10,
            height: 1.1,
            color: Colors.red.shade400,
          ),
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildOpeningDayRow(OpeningHourDay day) {
    final enabled = _openingDayEnabled[day] ?? false;
    final ranges = _openingHourRanges[day]!;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.fromLTRB(12, 8, 8, enabled ? 10 : 8),
        decoration: BoxDecoration(
          color: enabled ? Colors.white : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: enabled
                ? AppColors.primary.withValues(alpha: 0.18)
                : AppColors.divider,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _dayTitle(day),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: enabled
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                Transform.scale(
                  scale: 0.82,
                  child: Switch.adaptive(
                    value: enabled,
                    activeThumbColor: AppColors.teal,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (value) {
                      setState(() {
                        _openingDayEnabled[day] = value;
                        if (value && ranges.isEmpty) {
                          ranges.add(
                            _OpeningHourRangeInput(
                              start: '09:00',
                              end: '17:00',
                            ),
                          );
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
            if (enabled) ...[
              const SizedBox(height: 6),
              ...ranges.asMap().entries.map((entry) {
                final index = entry.key;
                final range = entry.value;

                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == ranges.length - 1 ? 0 : 6,
                  ),
                  child: Row(
                    children: [
                      _buildCompactTimeField(
                        controller: range.startController,
                        onTap: () =>
                            _pickOpeningTime(range: range, isStart: true),
                        validator: (value) => _validateOpeningTime(
                          day: day,
                          range: range,
                          value: value,
                          isStart: true,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '–',
                          style: TextStyle(
                            color: AppColors.textHint,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _buildCompactTimeField(
                        controller: range.endController,
                        onTap: () =>
                            _pickOpeningTime(range: range, isStart: false),
                        validator: (value) => _validateOpeningTime(
                          day: day,
                          range: range,
                          value: value,
                          isStart: false,
                        ),
                      ),
                      if (ranges.length > 1)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          tooltip: LocaleKey.remove.tr,
                          onPressed: () => _removeOpeningRange(day, range),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppColors.textHint,
                          ),
                        ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 2),
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  onTap: () => _addOpeningRange(day),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_circle_outline_rounded,
                          size: 15,
                          color: AppColors.primary.withValues(alpha: 0.85),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          LocaleKey.add.tr,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w500,
                            fontSize: 12,
                            color: AppColors.primary.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickOpeningTime({
    required _OpeningHourRangeInput range,
    required bool isStart,
  }) async {
    final controller = isStart ? range.startController : range.endController;
    final initialTime =
        _parseTimeOfDay(controller.text) ??
        TimeOfDay(hour: isStart ? 9 : 17, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );

    if (picked == null) return;
    controller.text =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {});
  }

  String? _validateOpeningTime({
    required OpeningHourDay day,
    required _OpeningHourRangeInput range,
    required String? value,
    required bool isStart,
  }) {
    if (!(_openingDayEnabled[day] ?? false)) return null;

    final time = value?.trim() ?? '';
    if (time.isEmpty) {
      return LocaleKey.enterField.trParams({
        'field': isStart ? LocaleKey.start.tr : LocaleKey.end.tr,
      });
    }
    if (!OpeningHourModel.isValidTimeValue(time)) {
      return LocaleKey.invalidTime.tr;
    }

    final start = range.startController.text.trim();
    final end = range.endController.text.trim();
    if (OpeningHourModel.isValidTimeValue(start) &&
        OpeningHourModel.isValidTimeValue(end) &&
        _timeToMinutes(start) >= _timeToMinutes(end)) {
      return LocaleKey.endTimeAfterStart.tr;
    }

    if (!isStart &&
        OpeningHourModel.isValidTimeValue(start) &&
        OpeningHourModel.isValidTimeValue(end) &&
        _hasOpeningRangeOverlap(day, range)) {
      return LocaleKey.openingTimesOverlap.tr;
    }

    return null;
  }

  OpeningHourModel _buildOpeningHoursModel() {
    return OpeningHourModel(
      hours: {
        for (final day in OpeningHourDay.values)
          if (_openingDayEnabled[day] ?? false)
            day: _openingHourRanges[day]!
                .map(
                  (range) =>
                      '${range.startController.text.trim()}-${range.endController.text.trim()}',
                )
                .toList(),
      },
    );
  }

  void _addOpeningRange(OpeningHourDay day) {
    setState(() {
      _openingHourRanges[day]!.add(
        _OpeningHourRangeInput(start: '14:30', end: '16:30'),
      );
    });
  }

  void _removeOpeningRange(OpeningHourDay day, _OpeningHourRangeInput range) {
    setState(() {
      _openingHourRanges[day]!.remove(range);
      range.dispose();
    });
  }

  bool _hasOpeningRangeOverlap(
    OpeningHourDay day,
    _OpeningHourRangeInput currentRange,
  ) {
    final currentStart = _timeToMinutes(
      currentRange.startController.text.trim(),
    );
    final currentEnd = _timeToMinutes(currentRange.endController.text.trim());

    for (final range in _openingHourRanges[day]!) {
      if (identical(range, currentRange)) continue;

      final start = range.startController.text.trim();
      final end = range.endController.text.trim();
      if (!OpeningHourModel.isValidTimeValue(start) ||
          !OpeningHourModel.isValidTimeValue(end)) {
        continue;
      }

      if (currentStart < _timeToMinutes(end) &&
          currentEnd > _timeToMinutes(start)) {
        return true;
      }
    }

    return false;
  }

  TimeOfDay? _parseTimeOfDay(String value) {
    if (!OpeningHourModel.isValidTimeValue(value)) return null;
    final parts = value.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  int _timeToMinutes(String value) {
    final parts = value.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  String _localizedTitle(String titleEn, String titleDe) {
    return Get.locale?.languageCode == 'de' ? titleDe : titleEn;
  }

  String _dayTitle(OpeningHourDay day) {
    final isGerman = Get.locale?.languageCode == 'de';
    switch (day) {
      case OpeningHourDay.monday:
        return isGerman ? 'Montag' : 'Monday';
      case OpeningHourDay.tuesday:
        return isGerman ? 'Dienstag' : 'Tuesday';
      case OpeningHourDay.wednesday:
        return isGerman ? 'Mittwoch' : 'Wednesday';
      case OpeningHourDay.thursday:
        return isGerman ? 'Donnerstag' : 'Thursday';
      case OpeningHourDay.friday:
        return isGerman ? 'Freitag' : 'Friday';
      case OpeningHourDay.saturday:
        return isGerman ? 'Samstag' : 'Saturday';
      case OpeningHourDay.sunday:
        return isGerman ? 'Sonntag' : 'Sunday';
    }
  }

  Widget _buildCustomTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumber = false,
    bool obscureText = false,
    bool showToggle = false,
    TextInputType? inputType,
    VoidCallback? onToggleObscure,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    bool readOnly = false,
    VoidCallback? onTap,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      readOnly: readOnly,
      onTap: onTap,
      scrollPadding: const EdgeInsets.only(bottom: 100),
      keyboardType:
          inputType ?? (isNumber ? TextInputType.number : TextInputType.text),
      inputFormatters: isNumber ? [FilteringTextInputFormatter.digitsOnly] : [],
      style: const TextStyle(
        fontWeight: FontWeight.w500,
        fontFamily: 'Poppins',
      ),
      decoration: _inputDecoration(label, icon).copyWith(
        suffixIcon: showToggle
            ? IconButton(
                icon: Icon(
                  obscureText ? Icons.visibility_off : Icons.visibility,
                  color: Colors.grey,
                ),
                onPressed: onToggleObscure,
              )
            : null,
      ),
      validator:
          validator ??
          (value) {
            if (value == null || value.trim().isEmpty) {
              return LocaleKey.enterField.trParams({'field': label});
            }
            return null;
          },
      onChanged: onChanged,
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        color: AppColors.primary,
        fontFamily: 'Poppins',
      ),
      prefixIcon: Icon(icon, color: AppColors.blue, size: 22),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 2.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 2.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 2.0),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.shade400, width: 1.0),
      ),
    );
  }
}
```

### `lib/screens/auth/role_selection_screen.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:maintenance_application_flutter/constants/colors.dart';
import 'package:maintenance_application_flutter/constants/dimensions.dart';
import 'package:maintenance_application_flutter/localization/locale_keys.dart';
import 'package:maintenance_application_flutter/screens/auth/profile_setup_screen.dart';
import 'package:maintenance_application_flutter/widgets/common_button.dart';
import 'package:maintenance_application_flutter/widgets/fitted_text_widget.dart';

import '../../models/user_model.dart';

void showRoleSelectionDialog(Map<String, dynamic> userDataForRegistration) {
  Get.generalDialog(
    pageBuilder: (context, animation, secondaryAnimation) {
      return Align(
        alignment: Alignment.center,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadiusGeometry.circular(20),
          ),
          child: RoleSelectionWidget(
            userDataForRegistration: userDataForRegistration,
          ),
        ),
      );
    },
    barrierDismissible: true,
    barrierLabel: "role_selection_dialog",
  );
}

class RoleSelectionWidget extends StatefulWidget {
  const RoleSelectionWidget({super.key, required this.userDataForRegistration});
  final Map<String, dynamic> userDataForRegistration;

  @override
  State<RoleSelectionWidget> createState() => _RoleSelectionWidgetState();
}

class _RoleSelectionWidgetState extends State<RoleSelectionWidget> {
  int _selectedIndex = 0;

  List<_RoleData> get _roles => [
    _RoleData(
      title: LocaleKey.serviceProvider.tr,
      icon: Icons.handyman_outlined,
    ),
    _RoleData(
      title: LocaleKey.propertyManager.tr,
      icon: Icons.business_outlined,
    ),
    _RoleData(
      title: LocaleKey.landlord.tr,
      icon: Icons.home_work_outlined,
    ),
  ];

  void _onContinue() {
    UserRole selectedRole = () {
      switch (_selectedIndex) {
        case 0:
          return UserRole.worker;
        case 1:
          return UserRole.manager;
        case 2:
          return UserRole.landlord;

        default:
          return UserRole.worker;
      }
    }();

    Get.off(
      () => ProfileSetupScreen(
        role: selectedRole,
        userDataForRegistration: widget.userDataForRegistration,
      ),
      routeName: "profile-setup",
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = AppDimensions.contentPadding(context);

    return SingleChildScrollView(
      padding: EdgeInsets.all(padding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppDimensions.maxFormWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 72,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Center(
                    child: Text(
                      LocaleKey.selectYourRole.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      onPressed: () => Get.back(),
                      icon: const Icon(Icons.cancel_outlined),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(),
            const SizedBox(height: AppDimensions.spacing24),
            ...List.generate(_roles.length, (index) {
              final role = _roles[index];
              final isSelected = _selectedIndex == index;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.spacing8),
                child: InkWell(
                  onTap: () => setState(() => _selectedIndex = index),
                  borderRadius: BorderRadius.circular(AppDimensions.radius12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.spacing4,
                      vertical: AppDimensions.spacing8,
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: isSelected,
                          activeColor: AppColors.primary,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          onChanged: (_) =>
                              setState(() => _selectedIndex = index),
                        ),
                        Icon(
                          role.icon,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppDimensions.spacing12),
                        Expanded(
                          child: FittedText(
                            role.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                    .animate()
                    .fadeIn(delay: (150 * (index + 1)).ms),
              );
            }),
            const SizedBox(height: AppDimensions.spacing24),
            CommonButton(
              label: LocaleKey.continue_.tr,
              onPressed: _onContinue,
            ).animate().fadeIn(delay: 500.ms),
          ],
        ),
      ),
    );
  }
}

class _RoleData {
  const _RoleData({
    required this.title,
    required this.icon,
  });

  final String title;
  final IconData icon;
}
```

### `lib/screens/auth/registration_screen.dart`

```dart
import 'package:c2c_kit_flutter/c2c_kit_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:maintenance_application_flutter/localization/localization.dart';
import 'package:maintenance_application_flutter/routes/app_pages.dart';
import 'package:maintenance_application_flutter/routes/app_routes.dart';
import '../../utils/auth_utils.dart';
import '../../widgets/show_loading.dart';
import 'role_selection_screen.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  Future<void> _onLocaleChanged(Locale? locale) async {
    if (locale == null) return;
    await changeLocal(locale);
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      if (isUserLoggedIn && getHomeRoute != null) {
        Get.offAllNamed(getHomeRoute!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final locale = resolveSupportedLocale(Get.locale);
    final l10n = KitL10n(locale);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(l10n.signUp),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<Locale>(
                value: locale,
                items: supportedLocales
                    .map(
                      (supportedLocale) => DropdownMenuItem(
                        value: supportedLocale,
                        child: Text(supportedLocale.languageCode.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: _onLocaleChanged,
              ),
            ),
          ),
        ],
      ),
      body: C2cSignUpView(
        app: C2cApp.maintenance,
        locale: locale,
        isDebugMode: kDebugMode,
        onLoginTap: () {
          Get.offNamed(AppRoutes.login);
        },
        onSuccess: (tokens, body) async {
          showLoading();
          await saveUserTokensEmailToLocalStorage(
            email: (body['email'] as String?)?.trim() ?? '',
            authTokens: tokens,
          );
          dismissLoadingWidget();
          showRoleSelectionDialog(body);
        },
      ),
    );
  }
}
```

### `lib/widgets/phone_number_field.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:maintenance_application_flutter/constants/colors.dart';
import 'package:maintenance_application_flutter/constants/country_dial_codes.dart';
import 'package:maintenance_application_flutter/constants/dimensions.dart';
import 'package:maintenance_application_flutter/localization/locale_keys.dart';

/// The national number is split into groups of 3 digits, except the third
/// group which has only 2, e.g. `176 436 68 403 123 4`.
const int _kDefaultGroupSize = 3;
const Map<int, int> _kGroupSizeOverrides = {2: 2}; // third group (index 2)
const int _kMaxDigits = 15;
const String _kGroupSeparator = ' ';

int _groupSize(int groupIndex) =>
    _kGroupSizeOverrides[groupIndex] ?? _kDefaultGroupSize;

String _formatGrouped(String digits) {
  final buffer = StringBuffer();
  var start = 0;
  var groupIndex = 0;
  while (start < digits.length) {
    final end = (start + _groupSize(groupIndex)).clamp(0, digits.length);
    if (groupIndex > 0) buffer.write(_kGroupSeparator);
    buffer.write(digits.substring(start, end));
    start = end;
    groupIndex++;
  }
  return buffer.toString();
}

class _GroupedDigitsFormatter extends TextInputFormatter {
  final int maxDigits = _kMaxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final cursor = newValue.selection.end.clamp(0, text.length);

    final digitsBeforeCursor = text
        .substring(0, cursor)
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > maxDigits) digits = digits.substring(0, maxDigits);

    final formatted = _formatGrouped(digits);
    final targetDigits = digitsBeforeCursor.clamp(0, digits.length);

    // Map the cursor (counted in digits) back into the formatted string.
    var seen = 0;
    var offset = 0;
    while (offset < formatted.length && seen < targetDigits) {
      if (RegExp(r'\d').hasMatch(formatted[offset])) seen++;
      offset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

class PhoneNumberField extends StatefulWidget {
  const PhoneNumberField({
    super.key,
    required this.label,
    required this.onChanged,
    this.initialCountryIso2 = 'DE',
    this.initialNationalNumber = '',
    this.showCountryCode = true,
    this.icon = Icons.phone_outlined,
    this.validator,
  });

  final String label;
  final ValueChanged<String> onChanged;
  final String initialCountryIso2;
  final String initialNationalNumber;

  /// When false, only the grouped number field is shown (no country code).
  final bool showCountryCode;
  final IconData icon;
  final String? Function(String?)? validator;

  @override
  State<PhoneNumberField> createState() => _PhoneNumberFieldState();
}

class _PhoneNumberFieldState extends State<PhoneNumberField> {
  late CountryDialCode _selectedCountry;
  late final TextEditingController _controller;
  FormFieldState<String>? _formFieldState;

  @override
  void initState() {
    super.initState();
    _selectedCountry = countryDialCodeByIso2(widget.initialCountryIso2);

    final digits = widget.initialNationalNumber.replaceAll(RegExp(r'\D'), '');
    _controller = TextEditingController(text: _formatGrouped(digits));

    WidgetsBinding.instance.addPostFrameCallback((_) => _emitValue());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _nationalNumber => _controller.text.replaceAll(RegExp(r'\D'), '');

  String get _fullNumber {
    final national = _nationalNumber;
    if (national.isEmpty) return '';
    if (!widget.showCountryCode) return national;
    return '+${_selectedCountry.dialCode}$national';
  }

  void _emitValue() {
    final value = _fullNumber;
    widget.onChanged(value);
    _formFieldState?.didChange(value);
  }

  Future<void> _pickCountry() async {
    final isGerman = Get.locale?.languageCode == 'de';
    final countries = sortedCountryDialCodes(isGerman: isGerman);
    final searchController = TextEditingController();

    final selected = await showModalBottomSheet<CountryDialCode>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.radius20),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final query = searchController.text.trim().toLowerCase();
            final filtered = countries.where((country) {
              if (query.isEmpty) return true;
              final name = country.localizedName(isGerman).toLowerCase();
              return name.contains(query) ||
                  country.dialCode.contains(query) ||
                  country.iso2.toLowerCase().contains(query);
            }).toList();

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.75,
                child: Column(
                  children: [
                    const SizedBox(height: AppDimensions.spacing12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppDimensions.spacing16),
                      child: TextField(
                        controller: searchController,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: LocaleKey.search.tr,
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final country = filtered[index];
                          final isSelected =
                              country.iso2 == _selectedCountry.iso2 &&
                              country.dialCode == _selectedCountry.dialCode;
                          return ListTile(
                            selected: isSelected,
                            selectedTileColor: AppColors.chipBackground,
                            title: Text(
                              country.localizedName(isGerman),
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                            trailing: Text(
                              '+${country.dialCode}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            onTap: () =>
                                Navigator.of(sheetContext).pop(country),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    searchController.dispose();
    if (selected == null) return;
    setState(() => _selectedCountry = selected);
    _emitValue();
  }

  OutlineInputBorder _border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  /// Prefix inside the field: icon (+ country code selector), so the field has
  /// exactly the same size and style as every other text field.
  Widget _buildPrefix() {
    return Padding(
      padding: const EdgeInsets.only(left: 12, right: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(widget.icon, color: AppColors.blue, size: 22),
          if (widget.showCountryCode) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: _pickCountry,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '+${_selectedCountry.dialCode}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary,
                        fontSize: 16,
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: 1,
              height: 24,
              margin: const EdgeInsets.only(left: 4, right: 4),
              color: AppColors.border,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: _fullNumber,
      validator:
          widget.validator ??
          (value) {
            if (_nationalNumber.isEmpty) {
              return LocaleKey.enterField.trParams({'field': widget.label});
            }
            if (_nationalNumber.length < 6) {
              return LocaleKey.phoneNumberRequired.tr;
            }
            return null;
          },
      builder: (field) {
        _formFieldState = field;
        return TextField(
          controller: _controller,
          keyboardType: TextInputType.phone,
          inputFormatters: [_GroupedDigitsFormatter()],
          style: const TextStyle(
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
          ),
          decoration: InputDecoration(
            labelText: widget.label,
            labelStyle: const TextStyle(
              color: AppColors.primary,
              fontFamily: 'Poppins',
            ),
            prefixIcon: _buildPrefix(),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 0,
              minHeight: 0,
            ),
            errorText: field.errorText,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 20,
            ),
            border: _border(AppColors.primary, 2),
            enabledBorder: _border(AppColors.primary, 2),
            focusedBorder: _border(AppColors.primary, 2),
            errorBorder: _border(Colors.red.shade400, 1),
            focusedErrorBorder: _border(Colors.red.shade400, 2),
          ),
          onChanged: (_) {
            setState(() {});
            _emitValue();
          },
        );
      },
    );
  }
}
```

### `lib/constants/country_dial_codes.dart`

```dart
class CountryDialCode {
  const CountryDialCode({
    required this.iso2,
    required this.nameEn,
    required this.nameDe,
    required this.dialCode,
  });

  final String iso2;
  final String nameEn;
  final String nameDe;
  final String dialCode;

  String localizedName(bool isGerman) => isGerman ? nameDe : nameEn;
}

const List<CountryDialCode> kCountryDialCodes = [
  CountryDialCode(iso2: 'AF', nameEn: 'Afghanistan', nameDe: 'Afghanistan', dialCode: '93'),
  CountryDialCode(iso2: 'EG', nameEn: 'Egypt', nameDe: 'Ägypten', dialCode: '20'),
  CountryDialCode(iso2: 'AL', nameEn: 'Albania', nameDe: 'Albanien', dialCode: '355'),
  CountryDialCode(iso2: 'DZ', nameEn: 'Algeria', nameDe: 'Algerien', dialCode: '213'),
  CountryDialCode(iso2: 'AD', nameEn: 'Andorra', nameDe: 'Andorra', dialCode: '376'),
  CountryDialCode(iso2: 'AO', nameEn: 'Angola', nameDe: 'Angola', dialCode: '244'),
  CountryDialCode(iso2: 'AG', nameEn: 'Antigua and Barbuda', nameDe: 'Antigua und Barbuda', dialCode: '1268'),
  CountryDialCode(iso2: 'GQ', nameEn: 'Equatorial Guinea', nameDe: 'Äquatorialguinea', dialCode: '240'),
  CountryDialCode(iso2: 'AR', nameEn: 'Argentina', nameDe: 'Argentinien', dialCode: '54'),
  CountryDialCode(iso2: 'AM', nameEn: 'Armenia', nameDe: 'Armenien', dialCode: '374'),
  CountryDialCode(iso2: 'AZ', nameEn: 'Azerbaijan', nameDe: 'Aserbaidschan', dialCode: '994'),
  CountryDialCode(iso2: 'ET', nameEn: 'Ethiopia', nameDe: 'Äthiopien', dialCode: '251'),
  CountryDialCode(iso2: 'AU', nameEn: 'Australia', nameDe: 'Australien', dialCode: '61'),
  CountryDialCode(iso2: 'BS', nameEn: 'Bahamas', nameDe: 'Bahamas', dialCode: '1242'),
  CountryDialCode(iso2: 'BH', nameEn: 'Bahrain', nameDe: 'Bahrain', dialCode: '973'),
  CountryDialCode(iso2: 'BD', nameEn: 'Bangladesh', nameDe: 'Bangladesch', dialCode: '880'),
  CountryDialCode(iso2: 'BB', nameEn: 'Barbados', nameDe: 'Barbados', dialCode: '1246'),
  CountryDialCode(iso2: 'BY', nameEn: 'Belarus', nameDe: 'Belarus', dialCode: '375'),
  CountryDialCode(iso2: 'BE', nameEn: 'Belgium', nameDe: 'Belgien', dialCode: '32'),
  CountryDialCode(iso2: 'BZ', nameEn: 'Belize', nameDe: 'Belize', dialCode: '501'),
  CountryDialCode(iso2: 'BJ', nameEn: 'Benin', nameDe: 'Benin', dialCode: '229'),
  CountryDialCode(iso2: 'BT', nameEn: 'Bhutan', nameDe: 'Bhutan', dialCode: '975'),
  CountryDialCode(iso2: 'BO', nameEn: 'Bolivia', nameDe: 'Bolivien', dialCode: '591'),
  CountryDialCode(iso2: 'BA', nameEn: 'Bosnia and Herzegovina', nameDe: 'Bosnien und Herzegowina', dialCode: '387'),
  CountryDialCode(iso2: 'BW', nameEn: 'Botswana', nameDe: 'Botswana', dialCode: '267'),
  CountryDialCode(iso2: 'BR', nameEn: 'Brazil', nameDe: 'Brasilien', dialCode: '55'),
  CountryDialCode(iso2: 'BN', nameEn: 'Brunei', nameDe: 'Brunei', dialCode: '673'),
  CountryDialCode(iso2: 'BG', nameEn: 'Bulgaria', nameDe: 'Bulgarien', dialCode: '359'),
  CountryDialCode(iso2: 'BF', nameEn: 'Burkina Faso', nameDe: 'Burkina Faso', dialCode: '226'),
  CountryDialCode(iso2: 'BI', nameEn: 'Burundi', nameDe: 'Burundi', dialCode: '257'),
  CountryDialCode(iso2: 'CL', nameEn: 'Chile', nameDe: 'Chile', dialCode: '56'),
  CountryDialCode(iso2: 'CN', nameEn: 'China', nameDe: 'China', dialCode: '86'),
  CountryDialCode(iso2: 'CR', nameEn: 'Costa Rica', nameDe: 'Costa Rica', dialCode: '506'),
  CountryDialCode(iso2: 'CI', nameEn: 'Ivory Coast', nameDe: 'Côte d’Ivoire', dialCode: '225'),
  CountryDialCode(iso2: 'DK', nameEn: 'Denmark', nameDe: 'Dänemark', dialCode: '45'),
  CountryDialCode(iso2: 'DE', nameEn: 'Germany', nameDe: 'Deutschland', dialCode: '49'),
  CountryDialCode(iso2: 'DM', nameEn: 'Dominica', nameDe: 'Dominica', dialCode: '1767'),
  CountryDialCode(iso2: 'DO', nameEn: 'Dominican Republic', nameDe: 'Dominikanische Republik', dialCode: '1809'),
  CountryDialCode(iso2: 'DJ', nameEn: 'Djibouti', nameDe: 'Dschibuti', dialCode: '253'),
  CountryDialCode(iso2: 'EC', nameEn: 'Ecuador', nameDe: 'Ecuador', dialCode: '593'),
  CountryDialCode(iso2: 'SV', nameEn: 'El Salvador', nameDe: 'El Salvador', dialCode: '503'),
  CountryDialCode(iso2: 'ER', nameEn: 'Eritrea', nameDe: 'Eritrea', dialCode: '291'),
  CountryDialCode(iso2: 'EE', nameEn: 'Estonia', nameDe: 'Estland', dialCode: '372'),
  CountryDialCode(iso2: 'FJ', nameEn: 'Fiji', nameDe: 'Fidschi', dialCode: '679'),
  CountryDialCode(iso2: 'FI', nameEn: 'Finland', nameDe: 'Finnland', dialCode: '358'),
  CountryDialCode(iso2: 'FR', nameEn: 'France', nameDe: 'Frankreich', dialCode: '33'),
  CountryDialCode(iso2: 'GA', nameEn: 'Gabon', nameDe: 'Gabun', dialCode: '241'),
  CountryDialCode(iso2: 'GM', nameEn: 'Gambia', nameDe: 'Gambia', dialCode: '220'),
  CountryDialCode(iso2: 'GE', nameEn: 'Georgia', nameDe: 'Georgien', dialCode: '995'),
  CountryDialCode(iso2: 'GH', nameEn: 'Ghana', nameDe: 'Ghana', dialCode: '233'),
  CountryDialCode(iso2: 'GD', nameEn: 'Grenada', nameDe: 'Grenada', dialCode: '1473'),
  CountryDialCode(iso2: 'GR', nameEn: 'Greece', nameDe: 'Griechenland', dialCode: '30'),
  CountryDialCode(iso2: 'GT', nameEn: 'Guatemala', nameDe: 'Guatemala', dialCode: '502'),
  CountryDialCode(iso2: 'GN', nameEn: 'Guinea', nameDe: 'Guinea', dialCode: '224'),
  CountryDialCode(iso2: 'GW', nameEn: 'Guinea-Bissau', nameDe: 'Guinea-Bissau', dialCode: '245'),
  CountryDialCode(iso2: 'GY', nameEn: 'Guyana', nameDe: 'Guyana', dialCode: '592'),
  CountryDialCode(iso2: 'HT', nameEn: 'Haiti', nameDe: 'Haiti', dialCode: '509'),
  CountryDialCode(iso2: 'HN', nameEn: 'Honduras', nameDe: 'Honduras', dialCode: '504'),
  CountryDialCode(iso2: 'HK', nameEn: 'Hong Kong', nameDe: 'Hongkong', dialCode: '852'),
  CountryDialCode(iso2: 'IN', nameEn: 'India', nameDe: 'Indien', dialCode: '91'),
  CountryDialCode(iso2: 'ID', nameEn: 'Indonesia', nameDe: 'Indonesien', dialCode: '62'),
  CountryDialCode(iso2: 'IQ', nameEn: 'Iraq', nameDe: 'Irak', dialCode: '964'),
  CountryDialCode(iso2: 'IR', nameEn: 'Iran', nameDe: 'Iran', dialCode: '98'),
  CountryDialCode(iso2: 'IE', nameEn: 'Ireland', nameDe: 'Irland', dialCode: '353'),
  CountryDialCode(iso2: 'IS', nameEn: 'Iceland', nameDe: 'Island', dialCode: '354'),
  CountryDialCode(iso2: 'IL', nameEn: 'Israel', nameDe: 'Israel', dialCode: '972'),
  CountryDialCode(iso2: 'IT', nameEn: 'Italy', nameDe: 'Italien', dialCode: '39'),
  CountryDialCode(iso2: 'JM', nameEn: 'Jamaica', nameDe: 'Jamaika', dialCode: '1876'),
  CountryDialCode(iso2: 'JP', nameEn: 'Japan', nameDe: 'Japan', dialCode: '81'),
  CountryDialCode(iso2: 'YE', nameEn: 'Yemen', nameDe: 'Jemen', dialCode: '967'),
  CountryDialCode(iso2: 'JO', nameEn: 'Jordan', nameDe: 'Jordanien', dialCode: '962'),
  CountryDialCode(iso2: 'KH', nameEn: 'Cambodia', nameDe: 'Kambodscha', dialCode: '855'),
  CountryDialCode(iso2: 'CM', nameEn: 'Cameroon', nameDe: 'Kamerun', dialCode: '237'),
  CountryDialCode(iso2: 'CA', nameEn: 'Canada', nameDe: 'Kanada', dialCode: '1'),
  CountryDialCode(iso2: 'CV', nameEn: 'Cape Verde', nameDe: 'Kap Verde', dialCode: '238'),
  CountryDialCode(iso2: 'KZ', nameEn: 'Kazakhstan', nameDe: 'Kasachstan', dialCode: '7'),
  CountryDialCode(iso2: 'QA', nameEn: 'Qatar', nameDe: 'Katar', dialCode: '974'),
  CountryDialCode(iso2: 'KE', nameEn: 'Kenya', nameDe: 'Kenia', dialCode: '254'),
  CountryDialCode(iso2: 'KG', nameEn: 'Kyrgyzstan', nameDe: 'Kirgisistan', dialCode: '996'),
  CountryDialCode(iso2: 'KI', nameEn: 'Kiribati', nameDe: 'Kiribati', dialCode: '686'),
  CountryDialCode(iso2: 'CO', nameEn: 'Colombia', nameDe: 'Kolumbien', dialCode: '57'),
  CountryDialCode(iso2: 'KM', nameEn: 'Comoros', nameDe: 'Komoren', dialCode: '269'),
  CountryDialCode(iso2: 'CG', nameEn: 'Congo', nameDe: 'Kongo', dialCode: '242'),
  CountryDialCode(iso2: 'CD', nameEn: 'DR Congo', nameDe: 'Kongo (Dem. Rep.)', dialCode: '243'),
  CountryDialCode(iso2: 'XK', nameEn: 'Kosovo', nameDe: 'Kosovo', dialCode: '383'),
  CountryDialCode(iso2: 'HR', nameEn: 'Croatia', nameDe: 'Kroatien', dialCode: '385'),
  CountryDialCode(iso2: 'CU', nameEn: 'Cuba', nameDe: 'Kuba', dialCode: '53'),
  CountryDialCode(iso2: 'KW', nameEn: 'Kuwait', nameDe: 'Kuwait', dialCode: '965'),
  CountryDialCode(iso2: 'LA', nameEn: 'Laos', nameDe: 'Laos', dialCode: '856'),
  CountryDialCode(iso2: 'LS', nameEn: 'Lesotho', nameDe: 'Lesotho', dialCode: '266'),
  CountryDialCode(iso2: 'LV', nameEn: 'Latvia', nameDe: 'Lettland', dialCode: '371'),
  CountryDialCode(iso2: 'LB', nameEn: 'Lebanon', nameDe: 'Libanon', dialCode: '961'),
  CountryDialCode(iso2: 'LR', nameEn: 'Liberia', nameDe: 'Liberia', dialCode: '231'),
  CountryDialCode(iso2: 'LY', nameEn: 'Libya', nameDe: 'Libyen', dialCode: '218'),
  CountryDialCode(iso2: 'LI', nameEn: 'Liechtenstein', nameDe: 'Liechtenstein', dialCode: '423'),
  CountryDialCode(iso2: 'LT', nameEn: 'Lithuania', nameDe: 'Litauen', dialCode: '370'),
  CountryDialCode(iso2: 'LU', nameEn: 'Luxembourg', nameDe: 'Luxemburg', dialCode: '352'),
  CountryDialCode(iso2: 'MG', nameEn: 'Madagascar', nameDe: 'Madagaskar', dialCode: '261'),
  CountryDialCode(iso2: 'MW', nameEn: 'Malawi', nameDe: 'Malawi', dialCode: '265'),
  CountryDialCode(iso2: 'MY', nameEn: 'Malaysia', nameDe: 'Malaysia', dialCode: '60'),
  CountryDialCode(iso2: 'MV', nameEn: 'Maldives', nameDe: 'Malediven', dialCode: '960'),
  CountryDialCode(iso2: 'ML', nameEn: 'Mali', nameDe: 'Mali', dialCode: '223'),
  CountryDialCode(iso2: 'MT', nameEn: 'Malta', nameDe: 'Malta', dialCode: '356'),
  CountryDialCode(iso2: 'MA', nameEn: 'Morocco', nameDe: 'Marokko', dialCode: '212'),
  CountryDialCode(iso2: 'MH', nameEn: 'Marshall Islands', nameDe: 'Marshallinseln', dialCode: '692'),
  CountryDialCode(iso2: 'MR', nameEn: 'Mauritania', nameDe: 'Mauretanien', dialCode: '222'),
  CountryDialCode(iso2: 'MU', nameEn: 'Mauritius', nameDe: 'Mauritius', dialCode: '230'),
  CountryDialCode(iso2: 'MX', nameEn: 'Mexico', nameDe: 'Mexiko', dialCode: '52'),
  CountryDialCode(iso2: 'FM', nameEn: 'Micronesia', nameDe: 'Mikronesien', dialCode: '691'),
  CountryDialCode(iso2: 'MD', nameEn: 'Moldova', nameDe: 'Moldau', dialCode: '373'),
  CountryDialCode(iso2: 'MC', nameEn: 'Monaco', nameDe: 'Monaco', dialCode: '377'),
  CountryDialCode(iso2: 'MN', nameEn: 'Mongolia', nameDe: 'Mongolei', dialCode: '976'),
  CountryDialCode(iso2: 'ME', nameEn: 'Montenegro', nameDe: 'Montenegro', dialCode: '382'),
  CountryDialCode(iso2: 'MZ', nameEn: 'Mozambique', nameDe: 'Mosambik', dialCode: '258'),
  CountryDialCode(iso2: 'MM', nameEn: 'Myanmar', nameDe: 'Myanmar', dialCode: '95'),
  CountryDialCode(iso2: 'NA', nameEn: 'Namibia', nameDe: 'Namibia', dialCode: '264'),
  CountryDialCode(iso2: 'NR', nameEn: 'Nauru', nameDe: 'Nauru', dialCode: '674'),
  CountryDialCode(iso2: 'NP', nameEn: 'Nepal', nameDe: 'Nepal', dialCode: '977'),
  CountryDialCode(iso2: 'NZ', nameEn: 'New Zealand', nameDe: 'Neuseeland', dialCode: '64'),
  CountryDialCode(iso2: 'NI', nameEn: 'Nicaragua', nameDe: 'Nicaragua', dialCode: '505'),
  CountryDialCode(iso2: 'NL', nameEn: 'Netherlands', nameDe: 'Niederlande', dialCode: '31'),
  CountryDialCode(iso2: 'NE', nameEn: 'Niger', nameDe: 'Niger', dialCode: '227'),
  CountryDialCode(iso2: 'NG', nameEn: 'Nigeria', nameDe: 'Nigeria', dialCode: '234'),
  CountryDialCode(iso2: 'KP', nameEn: 'North Korea', nameDe: 'Nordkorea', dialCode: '850'),
  CountryDialCode(iso2: 'MK', nameEn: 'North Macedonia', nameDe: 'Nordmazedonien', dialCode: '389'),
  CountryDialCode(iso2: 'NO', nameEn: 'Norway', nameDe: 'Norwegen', dialCode: '47'),
  CountryDialCode(iso2: 'OM', nameEn: 'Oman', nameDe: 'Oman', dialCode: '968'),
  CountryDialCode(iso2: 'AT', nameEn: 'Austria', nameDe: 'Österreich', dialCode: '43'),
  CountryDialCode(iso2: 'PK', nameEn: 'Pakistan', nameDe: 'Pakistan', dialCode: '92'),
  CountryDialCode(iso2: 'PW', nameEn: 'Palau', nameDe: 'Palau', dialCode: '680'),
  CountryDialCode(iso2: 'PS', nameEn: 'Palestine', nameDe: 'Palästina', dialCode: '970'),
  CountryDialCode(iso2: 'PA', nameEn: 'Panama', nameDe: 'Panama', dialCode: '507'),
  CountryDialCode(iso2: 'PG', nameEn: 'Papua New Guinea', nameDe: 'Papua-Neuguinea', dialCode: '675'),
  CountryDialCode(iso2: 'PY', nameEn: 'Paraguay', nameDe: 'Paraguay', dialCode: '595'),
  CountryDialCode(iso2: 'PE', nameEn: 'Peru', nameDe: 'Peru', dialCode: '51'),
  CountryDialCode(iso2: 'PH', nameEn: 'Philippines', nameDe: 'Philippinen', dialCode: '63'),
  CountryDialCode(iso2: 'PL', nameEn: 'Poland', nameDe: 'Polen', dialCode: '48'),
  CountryDialCode(iso2: 'PT', nameEn: 'Portugal', nameDe: 'Portugal', dialCode: '351'),
  CountryDialCode(iso2: 'RW', nameEn: 'Rwanda', nameDe: 'Ruanda', dialCode: '250'),
  CountryDialCode(iso2: 'RO', nameEn: 'Romania', nameDe: 'Rumänien', dialCode: '40'),
  CountryDialCode(iso2: 'RU', nameEn: 'Russia', nameDe: 'Russland', dialCode: '7'),
  CountryDialCode(iso2: 'SB', nameEn: 'Solomon Islands', nameDe: 'Salomonen', dialCode: '677'),
  CountryDialCode(iso2: 'ZM', nameEn: 'Zambia', nameDe: 'Sambia', dialCode: '260'),
  CountryDialCode(iso2: 'WS', nameEn: 'Samoa', nameDe: 'Samoa', dialCode: '685'),
  CountryDialCode(iso2: 'SM', nameEn: 'San Marino', nameDe: 'San Marino', dialCode: '378'),
  CountryDialCode(iso2: 'ST', nameEn: 'Sao Tome and Principe', nameDe: 'São Tomé und Príncipe', dialCode: '239'),
  CountryDialCode(iso2: 'SA', nameEn: 'Saudi Arabia', nameDe: 'Saudi-Arabien', dialCode: '966'),
  CountryDialCode(iso2: 'SE', nameEn: 'Sweden', nameDe: 'Schweden', dialCode: '46'),
  CountryDialCode(iso2: 'CH', nameEn: 'Switzerland', nameDe: 'Schweiz', dialCode: '41'),
  CountryDialCode(iso2: 'SN', nameEn: 'Senegal', nameDe: 'Senegal', dialCode: '221'),
  CountryDialCode(iso2: 'RS', nameEn: 'Serbia', nameDe: 'Serbien', dialCode: '381'),
  CountryDialCode(iso2: 'SC', nameEn: 'Seychelles', nameDe: 'Seychellen', dialCode: '248'),
  CountryDialCode(iso2: 'SL', nameEn: 'Sierra Leone', nameDe: 'Sierra Leone', dialCode: '232'),
  CountryDialCode(iso2: 'ZW', nameEn: 'Zimbabwe', nameDe: 'Simbabwe', dialCode: '263'),
  CountryDialCode(iso2: 'SG', nameEn: 'Singapore', nameDe: 'Singapur', dialCode: '65'),
  CountryDialCode(iso2: 'SK', nameEn: 'Slovakia', nameDe: 'Slowakei', dialCode: '421'),
  CountryDialCode(iso2: 'SI', nameEn: 'Slovenia', nameDe: 'Slowenien', dialCode: '386'),
  CountryDialCode(iso2: 'SO', nameEn: 'Somalia', nameDe: 'Somalia', dialCode: '252'),
  CountryDialCode(iso2: 'ES', nameEn: 'Spain', nameDe: 'Spanien', dialCode: '34'),
  CountryDialCode(iso2: 'LK', nameEn: 'Sri Lanka', nameDe: 'Sri Lanka', dialCode: '94'),
  CountryDialCode(iso2: 'KN', nameEn: 'Saint Kitts and Nevis', nameDe: 'St. Kitts und Nevis', dialCode: '1869'),
  CountryDialCode(iso2: 'LC', nameEn: 'Saint Lucia', nameDe: 'St. Lucia', dialCode: '1758'),
  CountryDialCode(iso2: 'VC', nameEn: 'Saint Vincent and the Grenadines', nameDe: 'St. Vincent und die Grenadinen', dialCode: '1784'),
  CountryDialCode(iso2: 'ZA', nameEn: 'South Africa', nameDe: 'Südafrika', dialCode: '27'),
  CountryDialCode(iso2: 'SD', nameEn: 'Sudan', nameDe: 'Sudan', dialCode: '249'),
  CountryDialCode(iso2: 'KR', nameEn: 'South Korea', nameDe: 'Südkorea', dialCode: '82'),
  CountryDialCode(iso2: 'SS', nameEn: 'South Sudan', nameDe: 'Südsudan', dialCode: '211'),
  CountryDialCode(iso2: 'SR', nameEn: 'Suriname', nameDe: 'Suriname', dialCode: '597'),
  CountryDialCode(iso2: 'SY', nameEn: 'Syria', nameDe: 'Syrien', dialCode: '963'),
  CountryDialCode(iso2: 'TJ', nameEn: 'Tajikistan', nameDe: 'Tadschikistan', dialCode: '992'),
  CountryDialCode(iso2: 'TW', nameEn: 'Taiwan', nameDe: 'Taiwan', dialCode: '886'),
  CountryDialCode(iso2: 'TZ', nameEn: 'Tanzania', nameDe: 'Tansania', dialCode: '255'),
  CountryDialCode(iso2: 'TH', nameEn: 'Thailand', nameDe: 'Thailand', dialCode: '66'),
  CountryDialCode(iso2: 'TL', nameEn: 'Timor-Leste', nameDe: 'Timor-Leste', dialCode: '670'),
  CountryDialCode(iso2: 'TG', nameEn: 'Togo', nameDe: 'Togo', dialCode: '228'),
  CountryDialCode(iso2: 'TO', nameEn: 'Tonga', nameDe: 'Tonga', dialCode: '676'),
  CountryDialCode(iso2: 'TT', nameEn: 'Trinidad and Tobago', nameDe: 'Trinidad und Tobago', dialCode: '1868'),
  CountryDialCode(iso2: 'TD', nameEn: 'Chad', nameDe: 'Tschad', dialCode: '235'),
  CountryDialCode(iso2: 'CZ', nameEn: 'Czechia', nameDe: 'Tschechien', dialCode: '420'),
  CountryDialCode(iso2: 'TN', nameEn: 'Tunisia', nameDe: 'Tunesien', dialCode: '216'),
  CountryDialCode(iso2: 'TR', nameEn: 'Turkey', nameDe: 'Türkei', dialCode: '90'),
  CountryDialCode(iso2: 'TM', nameEn: 'Turkmenistan', nameDe: 'Turkmenistan', dialCode: '993'),
  CountryDialCode(iso2: 'TV', nameEn: 'Tuvalu', nameDe: 'Tuvalu', dialCode: '688'),
  CountryDialCode(iso2: 'UG', nameEn: 'Uganda', nameDe: 'Uganda', dialCode: '256'),
  CountryDialCode(iso2: 'UA', nameEn: 'Ukraine', nameDe: 'Ukraine', dialCode: '380'),
  CountryDialCode(iso2: 'HU', nameEn: 'Hungary', nameDe: 'Ungarn', dialCode: '36'),
  CountryDialCode(iso2: 'UY', nameEn: 'Uruguay', nameDe: 'Uruguay', dialCode: '598'),
  CountryDialCode(iso2: 'UZ', nameEn: 'Uzbekistan', nameDe: 'Usbekistan', dialCode: '998'),
  CountryDialCode(iso2: 'VU', nameEn: 'Vanuatu', nameDe: 'Vanuatu', dialCode: '678'),
  CountryDialCode(iso2: 'VA', nameEn: 'Vatican City', nameDe: 'Vatikanstadt', dialCode: '379'),
  CountryDialCode(iso2: 'VE', nameEn: 'Venezuela', nameDe: 'Venezuela', dialCode: '58'),
  CountryDialCode(iso2: 'AE', nameEn: 'United Arab Emirates', nameDe: 'Vereinigte Arabische Emirate', dialCode: '971'),
  CountryDialCode(iso2: 'US', nameEn: 'United States', nameDe: 'Vereinigte Staaten', dialCode: '1'),
  CountryDialCode(iso2: 'GB', nameEn: 'United Kingdom', nameDe: 'Vereinigtes Königreich', dialCode: '44'),
  CountryDialCode(iso2: 'VN', nameEn: 'Vietnam', nameDe: 'Vietnam', dialCode: '84'),
  CountryDialCode(iso2: 'CF', nameEn: 'Central African Republic', nameDe: 'Zentralafrikanische Republik', dialCode: '236'),
  CountryDialCode(iso2: 'CY', nameEn: 'Cyprus', nameDe: 'Zypern', dialCode: '357'),
];

List<CountryDialCode> sortedCountryDialCodes({required bool isGerman}) {
  final countries = List<CountryDialCode>.from(kCountryDialCodes);
  countries.sort(
    (a, b) => a
        .localizedName(isGerman)
        .toLowerCase()
        .compareTo(b.localizedName(isGerman).toLowerCase()),
  );
  return countries;
}

CountryDialCode countryDialCodeByIso2(String iso2) {
  return kCountryDialCodes.firstWhere(
    (country) => country.iso2 == iso2,
    orElse: () => kCountryDialCodes.firstWhere((c) => c.iso2 == 'DE'),
  );
}
```

### `lib/providers/auth_provider.dart`

```dart
import '../models/response_model.dart';
import 'generic_provider.dart';

Future<ResponseModel> login(String email, String password) async {
  return postRequest(
    url: "$baseUrl/login",
    isShowLoading: false,
    body: {"email": email, "password": password},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
  );
}

Future<ResponseModel> signup(String email) async {
  return postRequest(
    url: "$baseUrl/initializeregistration",
    body: {"email": email},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(true, statusCode);
    },
  );
}

Future<ResponseModel> getUserProfile({bool isShowLoading = false}) {
  return postRequest(
    url: "$baseUrl/get_user_data",
    body: {},
    onSuccess: (data, statusCode) {
      Map<String, dynamic> response = data["response"];

      response.addAll({"paymentcheck": data["paymentcheck"] ?? false});

      return ResponseModel.value(response, statusCode);
    },
    isShowLoading: isShowLoading,
  );
}

Future<ResponseModel> deleteUser() {
  return postRequest(
    url: "$baseUrl/delete_user",
    body: {},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(true, statusCode);
    },
  );
}

Future<ResponseModel> updateProfile(Map<String, dynamic> body) {
  return postRequest(
    url: "$baseUrl/update_profile",
    body: {"parameters": body},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
  );
}

Future<ResponseModel> registerDevice({
  required String fcmToken,
  String? platform,
}) {
  final Map<String, dynamic> body = {"fcm_token": fcmToken};
  if (platform != null) {
    body["platform"] = platform;
  }

  return postRequest(
    url: "$baseUrl/register_device",
    body: body,
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
    isShowLoading: false,
  );
}

Future<ResponseModel> unregisterDevice({required String fcmToken}) {
  return postRequest(
    url: "$baseUrl/unregister_device",
    body: {"fcm_token": fcmToken},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
    isShowLoading: false,
  );
}

Future<ResponseModel> forgotPassword(String email) {
  return postRequest(
    url: "$baseUrl/forgotpwd",
    body: {"email": email},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(true, statusCode);
    },
  );
}

Future<ResponseModel> verifyOtp(String email, String otp) {
  return postRequest(
    url: "$baseUrl/verify_code",
    body: {"email": email, "code": otp},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(true, statusCode);
    },
  );
}

Future<ResponseModel> resetPassword(String email, String otp, String password) {
  return postRequest(
    url: "$baseUrl/resetpwd",
    body: {"email": email, "otp": otp, "password": password},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(true, statusCode);
    },
  );
}

Future<ResponseModel> registerUser(Map<String, dynamic> body) async {
  return postRequest(
    url: "$baseUrl/register",
    body: body,
    isShowLoading: false,
    onSuccess: (data, statusCode) {
      if (statusCode == 200) {
        return ResponseModel.value(data, statusCode);
      } else {
        return ResponseModel.error(
          statusCode: statusCode,
          data: data["message"],
        );
      }
    },
  );
}

// /add_session_for_payment

Future<ResponseModel> getStripeSession({bool isShowLoading = false}) {
  return postRequest(
    url: "$baseUrl/add_session_for_payment",
    body: {},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
    isShowLoading: isShowLoading,
  );
}

Future<ResponseModel> confirmAddingBankAccount() {
  return postRequest(
    url: "$baseUrl/add_bank_information",
    body: {"reason": "no"},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
    isShowLoading: false,
  );
}

Future<ResponseModel> deleteServiceData({required String s3Key}) {
  return postRequest(
    url: "$baseUrl/services/delete_media",
    body: {"s3_key": s3Key},
    onSuccess: (data, statusCode) {
      return ResponseModel.value(data, statusCode);
    },
  );
}
```

### `lib/providers/media_provider.dart`

```dart
import 'package:maintenance_application_flutter/widgets/show_loading.dart';

import '../models/media_model.dart';
import 'generic_provider.dart';
import '../models/response_model.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'dart:core';
import 'dart:developer';
import 'dart:convert';

enum MediaType {
  request(key: 'request_id', downloadUrlKey: 'request'),
  milestone(key: 'milestone_id', downloadUrlKey: 'milestone'),
  services(key: 'user_id', downloadUrlKey: 'services');

  final String key;
  final String downloadUrlKey;
  const MediaType({required this.key, required this.downloadUrlKey});
}

/// [objectId] is the id of the object to upload the file to.
/// [mediaType] is the type of the object to upload the file to.
///
Future<bool> uploadMedia({
  required PlatformFile file,
  required String objectId,
  required MediaType mediaType,
  bool isShowLoading = true,
}) async {
  try {
    if (isShowLoading) {
      showLoading();
    }
    final bytes = file.bytes;
    if (bytes == null) {
      throw Exception('File bytes are null (web upload requires bytes)');
    }

    final fileSize = bytes.length;
    final originalName = file.name;
    final extension = p.extension(originalName);
    final filename = '${const Uuid().v4()}$extension';

    // -------------------------------
    // Detect MIME type
    // -------------------------------
    final mimeType =
        lookupMimeType(originalName, headerBytes: bytes) ??
        'application/octet-stream';

    // -------------------------------
    // Backend endpoints
    // -------------------------------
    String uploadUrlEndpoint =
        '$baseUrl/${mediaType.downloadUrlKey}/get_upload_url';
    String confirmUploadEndpoint =
        '$baseUrl/${mediaType.downloadUrlKey}/confirm_upload';

    // -------------------------------
    // 1️⃣ Get presigned URL
    // -------------------------------

    final ResponseModel uploadUrlResponse = await postRequest(
      url: uploadUrlEndpoint,
      body: {
        'filename': filename,
        'file_type': mimeType,
        'size': fileSize.toString(),
        mediaType.key: objectId,
      },
      isShowLoading: false,
      onSuccess: (json, statusCode) {
        return ResponseModel.value(json, statusCode);
      },
    );

    // Handle specific error cases
    if (uploadUrlResponse.isError) {
      throw Exception(
        'Failed to get presigned URL: ${uploadUrlResponse.statusCode}',
      );
    }

    final uploadUrlData = uploadUrlResponse.data;

    final presignedUrl = uploadUrlData['upload_url'];
    final s3Key = uploadUrlData['s3_key'];

    if (presignedUrl == null || s3Key == null) {
      throw Exception('Invalid presigned URL response');
    }

    // -------------------------------
    // 2️⃣ Upload to S3 with Progress
    // -------------------------------

    final s3Response = await http.put(
      Uri.parse(presignedUrl),
      headers: {'Content-Type': mimeType},
      body: bytes,
    );

    log("PUT: presignedUrl :: ${jsonEncode(s3Response.body)}");

    // log("====\nFile uploaded to s3\n====");

    if (s3Response.statusCode != 200 && s3Response.statusCode != 204) {
      throw Exception('S3 upload failed with status ${s3Response.statusCode}');
    }

    // -------------------------------
    // 3️⃣ Confirm upload
    // -------------------------------

    final confirmResponse = await postRequest(
      url: confirmUploadEndpoint,
      body: {
        'filename': filename, // Store human readable name
        'size': fileSize,
        'media_type': mimeType,
        's3_key': s3Key,
        mediaType.key: objectId,
      },
      isShowLoading: false,
      onSuccess: (json, statusCode) {
        return ResponseModel.value(json, statusCode);
      },
    );

    if (confirmResponse.isError) {
      throw Exception('Confirm upload failed');
    }
    return true;
  } catch (e, x) {
    log("Upload error: $e");
    log("Stacktrace: $x");
    return false;
  } finally {
    if (isShowLoading) {
      dismissLoadingWidget();
    }
  }
}

Future<String?> getDownloadUrl({
  required MediaModel media,
  required MediaType mediaType,
}) async {
  try {
    String endpoint = '$baseUrl/${mediaType.downloadUrlKey}/get_download_url';
    final response = await postRequest(
      url: endpoint,
      body: {"s3_key": media.mediaUrl, "filename": media.filename},
      isShowLoading: false,
      onSuccess: (json, statusCode) {
        return ResponseModel.value(json["download_url"], statusCode);
      },
    );

    if (response.isError) {
      return null;
    }
    return response.data;
  } catch (e) {
    log("Error getting download URL: $e");
    return null;
  }
}
```

### `lib/models/opening_hour_model.dart`

```dart
import 'dart:convert';

enum OpeningHourDay {
  monday,
  tuesday,
  wednesday,
  thursday,
  friday,
  saturday,
  sunday,
}

class OpeningHourModel {
  static final RegExp _timeRangePattern = RegExp(
    r'^([01]\d|2[0-3]):[0-5]\d-([01]\d|2[0-3]):[0-5]\d$',
  );

  final Map<OpeningHourDay, List<String>> hours;

  OpeningHourModel({required Map<OpeningHourDay, List<String>> hours})
    : hours = Map.unmodifiable(
        hours.map(
          (day, ranges) => MapEntry(day, List<String>.unmodifiable(ranges)),
        ),
      ) {
    for (final ranges in this.hours.values) {
      for (final range in ranges) {
        if (!isValidTimeRange(range)) {
          throw ArgumentError.value(
            range,
            'hours',
            'Time range must be in 24-hour HH:mm-HH:mm format',
          );
        }
      }
    }
  }

  factory OpeningHourModel.fromJson(Map<String, dynamic> json) {
    return OpeningHourModel(
      hours: json.map(
        (day, ranges) => MapEntry(
          OpeningHourDay.values.byName(day),
          List<String>.from((ranges as List).map((range) => range.toString())),
        ),
      ),
    );
  }

  Map<String, dynamic> toJson() =>
      hours.map((day, ranges) => MapEntry(day.name, List<String>.from(ranges)));

  static bool isValidTimeRange(String value) =>
      _timeRangePattern.hasMatch(value);

  static bool isValidTimeValue(String value) =>
      RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value);

  static OpeningHourModel? parse(dynamic value) {
    if (value == null) return null;

    dynamic decoded = value;
    if (decoded is String) {
      if (decoded.trim().isEmpty) return null;
      try {
        decoded = jsonDecode(decoded);
        if (decoded is String) decoded = jsonDecode(decoded);
      } catch (_) {
        return null;
      }
    }

    if (decoded is! Map || decoded.isEmpty) return null;

    try {
      return OpeningHourModel.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }
}
```

### `lib/models/user_model.dart`

```dart
import 'dart:convert';

import 'package:c2c_kit_flutter/c2c_kit_flutter.dart';

import '../constants/data.dart';
import 'media_model.dart';
import 'opening_hour_model.dart';

enum UserRole {
  landlord,
  manager,

  // Service Provider
  worker,
}

class UserModel {
  final String id;
  final String name;
  final String surname;
  final String email;
  final String? street;
  final String? housenumber;
  final String? postalcode;
  final String city;
  final UserRole role;
  final String personalCode;
  final String? profileId;
  final String? birthDate;
  final String? birthPlace;
  final String? companyName;
  final String? companyNumber;
  final int? employeeCount;
  final String? legalForm;
  final List<OperationalZone> operationalZones;
  final String? phone;
  final List<WorkerNiche> profession;
  final WorkerQualification? qualification;
  final String? taxNumber;
  final String? websiteUrl;
  final OpeningHourModel? openingHours;

  /// PDF file
  final MediaModel? serviceData;

  /// TRUE: user didn't setup his bank account yet
  final bool paymentCheck;

  final TwoFaMethod? twoFaMethod;

  UserModel({
    required this.id,
    required this.name,
    required this.surname,
    required this.email,
    required this.city,
    required this.housenumber,
    required this.postalcode,
    required this.street,
    required this.role,
    required this.personalCode,
    this.profileId,
    this.birthDate,
    this.birthPlace,
    this.companyName,
    this.companyNumber,
    this.employeeCount,
    this.legalForm,
    this.operationalZones = const [],
    this.phone,
    this.profession = const [],
    this.qualification,
    this.taxNumber,
    this.websiteUrl,
    this.openingHours,
    this.serviceData,
    this.paymentCheck = true,
    this.twoFaMethod,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? user = json['user'];
    final Map<String, dynamic> profile = json['profile'] ?? json;
    final String? roleName = user?['role'] ?? json['role'];

    return UserModel(
      id: user?['user_id'] ?? json['user_id'] ?? json['id'],
      email: user?['email'] ?? json['email'],
      role: roleName != null
          ? UserRole.values.byName(roleName)
          : UserRole.landlord,
      personalCode:
          (user?['personal_code'] ??
                  json['personal_code'] ??
                  json['user_id'] ??
                  json['id'])
              .toString(),
      name: profile['name'] ?? '',
      surname: profile['surname'] ?? '',
      street: profile['street'] ?? '',
      housenumber: profile['house_number'] ?? '',
      postalcode: profile['postal_code'] ?? '',
      city: profile['city'] ?? '',
      profileId: profile['id']?.toString(),
      birthDate: profile['birth_date']?.toString(),
      birthPlace: profile['birth_place']?.toString(),
      companyName: profile['company_name']?.toString(),
      companyNumber: profile['company_number']?.toString(),
      employeeCount: _parseNullableInt(profile['employee_count']),
      legalForm: profile['legal_form']?.toString(),
      operationalZones: OperationalZone.parseList(profile['operational_zones']),
      phone: profile['phone']?.toString(),
      profession: WorkerNiche.values
          .where(
            (niche) =>
                (profile['profession'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList()
                    .contains(niche.id) ??
                false,
          )
          .toList(),
      qualification: WorkerQualification.fromId(
        profile['qualification']?.toString() ?? '',
      ),
      taxNumber: profile['tax_number']?.toString(),
      websiteUrl: profile['website_url']?.toString(),
      openingHours: OpeningHourModel.parse(profile['opening_hours']),
      serviceData: MediaModel.tryParse(json['service_data']),
      paymentCheck: json['paymentcheck'] ?? false,
      twoFaMethod: _parseTwoFaMethod(
        user?['two_fa_method'] ??
            profile['two_fa_method'] ??
            json['two_fa_method'],
      ),
    );
  }

  static TwoFaMethod? _parseTwoFaMethod(dynamic value) {
    if (value == null) return null;
    try {
      return TwoFaMethod.values.byName(value.toString());
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'surname': surname,
      'email': email,
      'street': street,
      'housenumber': housenumber,
      'postalcode': postalcode,
      'city': city,
      'role': role.name,
      'personal_code': personalCode,
      'profile_id': profileId,
      'birth_date': birthDate,
      'birth_place': birthPlace,
      'company_name': companyName,
      'company_number': companyNumber,
      'employee_count': employeeCount,
      'legal_form': legalForm,
      'operational_zones': operationalZones
          .map((zone) => zone.toJson())
          .toList(),
      'phone': phone,
      'profession': profession.map((niche) => niche.id).toList(),
      'qualification': qualification?.id,
      'tax_number': taxNumber,
      'website_url': websiteUrl,
      'opening_hours': openingHours != null
          ? jsonEncode(openingHours!.toJson())
          : null,
      'service_data': serviceData?.toJson(),
      'paymentcheck': paymentCheck,
      'two_fa_method': twoFaMethod?.name,
    };
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }
}

class OperationalZone {
  final String postcode;
  final String city;
  final String range;

  const OperationalZone({
    required this.postcode,
    required this.city,
    required this.range,
  });

  factory OperationalZone.fromJson(Map<String, dynamic> json) {
    return OperationalZone(
      postcode:
          (json['z_postcode'] ?? json['postcode'] ?? json['postal_code'] ?? '')
              .toString(),
      city: (json['z_city'] ?? json['city'] ?? '').toString(),
      range: (json['z_range'] ?? json['range'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'z_postcode': postcode, 'z_city': city, 'z_range': range};
  }

  static List<OperationalZone> parseList(dynamic value) {
    if (value == null) return [];

    dynamic decoded = value;
    if (decoded is String) {
      if (decoded.trim().isEmpty) return [];
      try {
        decoded = jsonDecode(decoded);
        if (decoded is String) decoded = jsonDecode(decoded);
      } catch (_) {
        return [];
      }
    }

    if (decoded is! List) return [];

    return decoded
        .whereType<Map>()
        .map(
          (zone) => OperationalZone.fromJson(Map<String, dynamic>.from(zone)),
        )
        .toList();
  }
}
```

### `lib/constants/data.dart (WorkerNiche + WorkerQualification only)`

```dart
enum WorkerNiche {
  roofer(
    id: 'roofer',
    titleEn: 'Roofer',
    titleDe: 'Dachdecker',
    icon: Icons.roofing_outlined,
  ),
  facadeBuilder(
    id: 'facade_builder',
    titleEn: 'Facade Builder',
    titleDe: 'Fassadenbauer',
    icon: Icons.house_siding_outlined,
  ),
  electrician(
    id: 'electrician',
    titleEn: 'Electrician',
    titleDe: 'Elektriker',
    icon: Icons.electrical_services_outlined,
  ),
  plumber(
    id: 'plumber',
    titleEn: 'Plumber (Gas-Water)',
    titleDe: 'Sanitär (Gas-Wasser)',
    icon: Icons.water_drop_outlined,
  ),
  heatingBuilder(
    id: 'heating_builder',
    titleEn: 'Heating Builder',
    titleDe: 'Heizungsbauer',
    icon: Icons.thermostat_outlined,
  ),
  painter(
    id: 'painter',
    titleEn: 'Painter',
    titleDe: 'Maler',
    icon: Icons.format_paint_outlined,
  ),
  floorLayer(
    id: 'floor_layer',
    titleEn: 'Floor Layer',
    titleDe: 'Bodenleger',
    icon: Icons.grid_view_rounded,
  ),
  tiler(
    id: 'tiler',
    titleEn: 'Tiler',
    titleDe: 'Fliesenleger',
    icon: Icons.grid_on_outlined,
  ),
  drywallBuilder(
    id: 'drywall_builder',
    titleEn: 'Drywall Builder',
    titleDe: 'Trockenbauer',
    icon: Icons.dashboard_outlined,
  ),
  mason(
    id: 'mason',
    titleEn: 'Mason',
    titleDe: 'Maurer',
    icon: Icons.foundation_outlined,
  ),
  windowBuilder(
    id: 'window_builder',
    titleEn: 'Window Builder',
    titleDe: 'Fensterbauer',
    icon: Icons.window_outlined,
  ),
  doorBuilder(
    id: 'door_builder',
    titleEn: 'Door Builder',
    titleDe: 'Türenbauer',
    icon: Icons.door_front_door_outlined,
  ),
  locksmithMetalworker(
    id: 'locksmith_metalworker',
    titleEn: 'Locksmith / Metalworker',
    titleDe: 'Schlosser / Metallbauer',
    icon: Icons.build_outlined,
  ),
  landscaping(
    id: 'landscaping',
    titleEn: 'Garden & Landscaping',
    titleDe: 'Garten- und Landschaftsbau',
    icon: Icons.grass_outlined,
  ),
  buildingCleaning(
    id: 'building_cleaning',
    titleEn: 'Building Cleaning',
    titleDe: 'Gebäudereinigung',
    icon: Icons.cleaning_services_outlined,
  ),
  pestControl(
    id: 'pest_control',
    titleEn: 'Pest Control',
    titleDe: 'Schädlingsbekämpfung',
    icon: Icons.pest_control_outlined,
  ),
  moldWaterDamage(
    id: 'mold_water_damage',
    titleEn: 'Mold & Water Damage Restoration',
    titleDe: 'Schimmel- und Wasserschadensanierung',
    icon: Icons.water_damage_outlined,
  ),
  caretakerService(
    id: 'caretaker_service',
    titleEn: 'Caretaker Service',
    titleDe: 'Hausmeisterservice',
    icon: Icons.handyman_outlined,
  ),
  assessorExpert(
    id: 'assessor_expert',
    titleEn: 'Assessor / Expert',
    titleDe: 'Gutachter / Sachverständiger',
    icon: Icons.assignment_outlined,
  );

  final String id;
  final String titleEn;
  final String titleDe;
  final IconData icon;

  const WorkerNiche({
    required this.id,
    required this.titleEn,
    required this.titleDe,
    required this.icon,
  });

  static WorkerNiche? fromId(String id) {
    for (final type in WorkerNiche.values) {
      if (type.id == id) return type;
    }
    return null;
  }
}

enum WorkerQualification {
  technician(
    id: 'technician',
    titleEn: 'Technician',
    titleDe: 'Techniker',
    icon: Icons.engineering_outlined,
  ),
  master(
    id: 'master',
    titleEn: 'Master',
    titleDe: 'Meister',
    icon: Icons.school_outlined,
  );

  final String id;
  final String titleEn;
  final String titleDe;
  final IconData icon;

  const WorkerQualification({
    required this.id,
    required this.titleEn,
    required this.titleDe,
    required this.icon,
  });

  static WorkerQualification? fromId(String id) {
    for (final qualification in WorkerQualification.values) {
      if (qualification.id == id) return qualification;
    }
    return null;
  }
}
```

---

## 8. Phone number UX rules (must stay consistent)

- Max **15** digits national number.
- Display grouping with single spaces: groups of 3, except the 3rd group is **2**
  → pattern `3-3-2-3-3-1` while typing.
- **Mobiltelefon:** country dial picker (all countries, alphabetical, searchable) + number;
  stored as `+{dialCode}{digits}`.
- **Festnetz / Fax:** no country code; stored as digits only.
- Fax is optional (validator returns null).

---

## 9. Suggested Cloud Kit surface (for implementers)

```dart
// Pseudocode API for the kit
Future<void> showMaintenanceProfileSetup({
  required BuildContext context,
  required Map<String, dynamic> signupBody, // from C2cSignUpView / toSignUpJson
  required Future<void> Function(Map<String, dynamic> registerBody) onRegister,
  required Future<void> Function(List<PlatformFile> documents) onUploadServiceDocs,
  required void Function({required String role}) onCompleted,
});
```

Register body must include `code: otpCodeHASH` after consent.
Worker must block submit until trade-license PDF is selected.

---

## 10. File index

| Path | Role |
|------|------|
| `lib/screens/auth/registration_screen.dart` | Kit signup → role dialog |
| `lib/screens/auth/role_selection_screen.dart` | Role picker |
| `lib/screens/auth/profile_setup_screen.dart` | Full profile form + submit |
| `lib/widgets/phone_number_field.dart` | Phone/fax input |
| `lib/constants/country_dial_codes.dart` | Dial codes |
| `lib/constants/data.dart` | Niches + qualifications |
| `lib/providers/auth_provider.dart` | Auth/register routes |
| `lib/providers/media_provider.dart` | Document upload |
| `lib/models/user_model.dart` | `UserRole` + profile model |
| `lib/models/opening_hour_model.dart` | Opening hours JSON |
| `lib/utils/auth_utils.dart` | 405 → cloud user → role dialog |
| `lib/providers/generic_provider.dart` | `baseUrl`, `postRequest` |

Generated for handoff to Cloud Kit.
