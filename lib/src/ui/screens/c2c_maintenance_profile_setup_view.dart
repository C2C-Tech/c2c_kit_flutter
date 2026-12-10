import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../constants/apps.dart';
import '../../../constants/colors.dart';
import '../../../constants/dimensions.dart';
import '../../api/models.dart';
import '../../maintenance/maintenance_api.dart';
import '../../maintenance/maintenance_role.dart';
import '../../maintenance/worker_catalog.dart';
import '../l10n/kit_l10n.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_message.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/kit_legal_consent.dart';
import '../widgets/kit_phone_field.dart';

/// Maintenance profile setup shown after cloud account registration.
///
/// Pops `true` when `POST /register` succeeds.
class C2cMaintenanceProfileSetupScreen extends StatefulWidget {
  const C2cMaintenanceProfileSetupScreen({
    super.key,
    required this.role,
    required this.signupBody,
    required this.accessToken,
    this.locale = KitL10n.defaultLocale,
    this.isDebugMode = false,
  });

  final MaintenanceRole role;
  final Map<String, dynamic> signupBody;
  final String accessToken;
  final Locale locale;
  final bool isDebugMode;

  @override
  State<C2cMaintenanceProfileSetupScreen> createState() =>
      _C2cMaintenanceProfileSetupScreenState();
}

class _PickedPdf {
  const _PickedPdf({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

class _C2cMaintenanceProfileSetupScreenState
    extends State<C2cMaintenanceProfileSetupScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<KitLegalConsentState> _legalConsentKey =
      GlobalKey<KitLegalConsentState>();

  late final TextEditingController _companyName;
  late final TextEditingController _employeeCount;
  late final TextEditingController _businessNumber;
  late final TextEditingController _taxNumber;
  late final TextEditingController _contactEmail;
  late final TextEditingController _website;
  late final TextEditingController _street;
  late final TextEditingController _houseNumber;
  late final TextEditingController _postalCode;
  late final TextEditingController _city;
  late final TextEditingController _nicheSearch;
  final FocusNode _nicheFocus = FocusNode();

  final Set<WorkerNiche> _niches = <WorkerNiche>{};
  String _qualification = WorkerQualification.technician.id;
  String _legalForm = '';
  String _zoneRange = '50';
  String _mobile = '';
  String _landline = '';
  String _fax = '';
  _PickedPdf? _tradeLicense;
  _PickedPdf? _taxIdFile;
  bool _saving = false;

  KitL10n get _l10n => KitL10n(widget.locale);
  bool get _isWorker => widget.role == MaintenanceRole.worker;
  bool get _isManager => widget.role == MaintenanceRole.manager;
  bool get _isLandlord => widget.role == MaintenanceRole.landlord;

  bool get _showBusinessNumber {
    final int? count = int.tryParse(_employeeCount.text.trim());
    return count != null && count > 0;
  }

  @override
  void initState() {
    super.initState();
    final bool debug = widget.isDebugMode;
    _companyName = TextEditingController(text: debug ? 'Company' : '');
    _employeeCount = TextEditingController(text: debug ? '10' : '');
    _businessNumber = TextEditingController(text: debug ? '123456' : '');
    _taxNumber = TextEditingController(text: debug ? '123456' : '');
    _contactEmail = TextEditingController(
      text: debug
          ? 'abc@c2c.com'
          : (widget.signupBody['email']?.toString() ?? ''),
    );
    _website = TextEditingController(text: debug ? 'https://company.com' : '');
    _street = TextEditingController(text: debug ? 'Musterstraße' : '');
    _houseNumber = TextEditingController(text: debug ? '12' : '');
    _postalCode = TextEditingController(text: debug ? '10115' : '');
    _city = TextEditingController(text: debug ? 'Berlin' : '');
    _nicheSearch = TextEditingController();
    if (debug && _isWorker) _niches.add(WorkerNiche.electrician);
    if (debug) _legalForm = _l10n.soleTrader;
  }

  @override
  void dispose() {
    _companyName.dispose();
    _employeeCount.dispose();
    _businessNumber.dispose();
    _taxNumber.dispose();
    _contactEmail.dispose();
    _website.dispose();
    _street.dispose();
    _houseNumber.dispose();
    _postalCode.dispose();
    _city.dispose();
    _nicheSearch.dispose();
    _nicheFocus.dispose();
    super.dispose();
  }

  List<String> get _legalForms => <String>[
    _l10n.soleTrader,
    _l10n.gbr,
    _l10n.gmbh,
    _l10n.ug,
  ];

  Map<String, dynamic> _profileFields() {
    return <String, dynamic>{
      'profession': _isWorker
          ? _niches.map((WorkerNiche niche) => niche.id).toList()
          : <String>[],
      'qualification': _isWorker ? _qualification : null,
      'company_name': _companyName.text.trim(),
      'legal_form': _legalForm.trim(),
      'employee_count': _employeeCount.text.trim(),
      'company_number': _showBusinessNumber ? _businessNumber.text.trim() : '',
      'tax_number': _taxNumber.text.trim(),
      'website_url': _website.text.trim(),
      'role': widget.role.name,
      'contact_email': _contactEmail.text.trim(),
      'phone': _isWorker ? _landline.trim() : '',
      'mobile_phone': _isWorker ? _mobile.trim() : '',
      'fax': _isWorker ? _fax.trim() : '',
      if (_isWorker) ...<String, dynamic>{
        'street': _street.text.trim(),
        'house_number': _houseNumber.text.trim(),
        'postal_code': _postalCode.text.trim(),
        'city': _city.text.trim(),
      },
      'opening_hours': jsonEncode(
        _isWorker
            ? <String, List<String>>{
                'monday': <String>['09:00-17:00'],
                'tuesday': <String>['09:00-17:00'],
                'wednesday': <String>['09:00-17:00'],
                'thursday': <String>['09:00-17:00'],
                'friday': <String>['09:00-17:00'],
              }
            : <String, dynamic>{},
      ),
      'zones': jsonEncode(
        _isWorker
            ? <Map<String, String>>[
                <String, String>{
                  'z_postcode': _postalCode.text.trim(),
                  'z_city': _city.text.trim(),
                  'z_range': _zoneRange,
                },
              ]
            : <Map<String, String>>[],
      ),
    };
  }

  Future<void> _save() async {
    final KitL10n l10n = _l10n;
    if (_formKey.currentState?.validate() != true) return;
    if (_isWorker && _tradeLicense == null) {
      showCustomMessage(context, l10n.tradeLicenseRequired, isError: true);
      return;
    }
    final KitLegalConsentState? consent = _legalConsentKey.currentState;
    if (consent == null || !consent.bothAccepted) {
      await consent?.showRequiredDialog(context);
      return;
    }

    setState(() => _saving = true);
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        ...widget.signupBody,
        ..._profileFields(),
        'code': otpCodeHASH,
      };

      Future<void> uploadDocuments() async {
        for (final _PickedPdf? file in <_PickedPdf?>[_taxIdFile, _tradeLicense]) {
          if (file == null) continue;
          await C2cMaintenanceApi.uploadServicePdf(
            accessToken: widget.accessToken,
            bytes: file.bytes,
            filename: file.name,
          );
        }
      }

      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        C2cMaintenanceApi.registerUser(
          accessToken: widget.accessToken,
          body: body,
        ),
        if (_isWorker) uploadDocuments(),
      ]);
      if (!mounted) return;
      final C2cKitApiResponse response = results.first! as C2cKitApiResponse;
      if (response.isError) {
        showCustomMessage(
          context,
          response.errorMessage.toString().isEmpty
              ? l10n.somethingWentWrong
              : response.errorMessage.toString(),
          isError: true,
        );
        return;
      }
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final KitL10n l10n = _l10n;
    return Scaffold(
      backgroundColor: KitColors.background,
      appBar: CustomAppBar(
        title: l10n.profileSetup,
        app: C2cApp.maintenance,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppDimensions.maxFormWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isWorker) ..._workerFields(l10n),
                      if (_isManager) ..._managerFields(l10n),
                      if (_isLandlord) _emailField(l10n),
                      const SizedBox(height: 24),
                      KitLegalConsent(
                        key: _legalConsentKey,
                        locale: widget.locale,
                      ),
                      const SizedBox(height: 24),
                      CustomButton(
                        label: l10n.save,
                        isLoading: _saving,
                        onPressed: _saving ? null : _save,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _workerFields(KitL10n l10n) {
    return <Widget>[
      _nicheField(l10n),
      const SizedBox(height: 16),
      _qualificationField(l10n),
      const SizedBox(height: 16),
      _legalFormField(l10n),
      const SizedBox(height: 16),
      CustomTextField(
        label: l10n.companyName,
        l10n: l10n,
        controller: _companyName,
        prefixIcon: Icons.business,
      ),
      const SizedBox(height: 16),
      CustomTextField(
        label: l10n.street,
        l10n: l10n,
        controller: _street,
        prefixIcon: Icons.signpost_outlined,
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: CustomTextField(
              label: l10n.houseNumberShort,
              l10n: l10n,
              controller: _houseNumber,
              prefixIcon: Icons.numbers,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: CustomTextField(
              label: l10n.postalCodeShort,
              l10n: l10n,
              controller: _postalCode,
              prefixIcon: Icons.location_on_outlined,
              keyboardType: TextInputType.number,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      CustomTextField(
        label: l10n.city,
        l10n: l10n,
        controller: _city,
        prefixIcon: Icons.location_city_outlined,
      ),
      const SizedBox(height: 16),
      KitPhoneField(
        label: l10n.mobilePhone,
        l10n: l10n,
        icon: Icons.smartphone_outlined,
        initialNationalNumber: widget.isDebugMode ? '1701234567' : '',
        onChanged: (String value) => _mobile = value,
      ),
      const SizedBox(height: 16),
      KitPhoneField(
        label: l10n.landline,
        l10n: l10n,
        showCountryCode: false,
        initialNationalNumber: widget.isDebugMode ? '2111234567' : '',
        onChanged: (String value) => _landline = value,
      ),
      const SizedBox(height: 16),
      KitPhoneField(
        label: l10n.fax,
        l10n: l10n,
        icon: Icons.print_outlined,
        showCountryCode: false,
        initialNationalNumber: widget.isDebugMode ? '3012345678' : '',
        validator: (_) => null,
        onChanged: (String value) => _fax = value,
      ),
      const SizedBox(height: 16),
      _emailField(l10n),
      const SizedBox(height: 16),
      CustomTextField(
        label: l10n.website,
        l10n: l10n,
        controller: _website,
        prefixIcon: Icons.language_outlined,
        keyboardType: TextInputType.url,
        validator: (_) => null,
      ),
      const SizedBox(height: 16),
      _zoneField(l10n),
      ..._companyDetails(l10n),
      const SizedBox(height: 16),
      Text(
        l10n.uploadCompanyDocuments,
        style: const TextStyle(fontSize: 14, color: KitColors.textSecondary),
      ),
      const SizedBox(height: 8),
      _pdfField(
        label: l10n.tradeLicense,
        file: _tradeLicense,
        required: true,
        onPicked: (_PickedPdf file) => _tradeLicense = file,
      ),
      const SizedBox(height: 16),
      _pdfField(
        label: l10n.taxIdDocument,
        file: _taxIdFile,
        onPicked: (_PickedPdf file) => _taxIdFile = file,
      ),
    ];
  }

  List<Widget> _managerFields(KitL10n l10n) {
    return <Widget>[
      CustomTextField(
        label: l10n.companyName,
        l10n: l10n,
        controller: _companyName,
        prefixIcon: Icons.business,
      ),
      const SizedBox(height: 16),
      _legalFormField(l10n),
      ..._companyDetails(l10n),
      const SizedBox(height: 16),
      _emailField(l10n),
      const SizedBox(height: 16),
      CustomTextField(
        label: l10n.website,
        l10n: l10n,
        controller: _website,
        prefixIcon: Icons.language_outlined,
        keyboardType: TextInputType.url,
        validator: (_) => null,
      ),
    ];
  }

  List<Widget> _companyDetails(KitL10n l10n) {
    return <Widget>[
      const SizedBox(height: 16),
      TextFormField(
        controller: _employeeCount,
        keyboardType: TextInputType.number,
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.digitsOnly,
        ],
        onChanged: (_) {
          if (!_showBusinessNumber) _businessNumber.clear();
          setState(() {});
        },
        validator: (String? value) {
          if (value == null || value.trim().isEmpty) {
            return l10n.fieldRequired(l10n.employeeCount);
          }
          return null;
        },
        decoration: kitInputDecoration(
          label: l10n.employeeCount,
          prefixIcon: Icons.people_outline,
        ),
      ),
      if (_showBusinessNumber) ...<Widget>[
        const SizedBox(height: 16),
        CustomTextField(
          label: l10n.businessNumber,
          l10n: l10n,
          controller: _businessNumber,
          prefixIcon: Icons.numbers,
        ),
      ],
      const SizedBox(height: 16),
      CustomTextField(
        label: l10n.taxNumber,
        l10n: l10n,
        controller: _taxNumber,
        prefixIcon: Icons.receipt_long_outlined,
      ),
    ];
  }

  Widget _emailField(KitL10n l10n) {
    return CustomTextField(
      label: l10n.email,
      l10n: l10n,
      controller: _contactEmail,
      prefixIcon: Icons.email_outlined,
      keyboardType: TextInputType.emailAddress,
      validator: (String? value) {
        if (value == null || value.trim().isEmpty) {
          return l10n.fieldRequired(l10n.email);
        }
        if (!value.contains('@')) return l10n.invalidEmail;
        return null;
      },
    );
  }

  Widget _legalFormField(KitL10n l10n) {
    return DropdownButtonFormField<String>(
      initialValue: _legalForm.isEmpty ? null : _legalForm,
      decoration: kitInputDecoration(
        label: l10n.legalForm,
        prefixIcon: Icons.business,
      ),
      items: _legalForms
          .map(
            (String form) => DropdownMenuItem<String>(
              value: form,
              child: Text(form),
            ),
          )
          .toList(),
      onChanged: (String? value) => setState(() => _legalForm = value ?? ''),
      validator: (String? value) {
        if (value == null || value.isEmpty) {
          return l10n.fieldRequired(l10n.legalForm);
        }
        return null;
      },
    );
  }

  Widget _qualificationField(KitL10n l10n) {
    return DropdownButtonFormField<String>(
      initialValue: _qualification,
      decoration: kitInputDecoration(
        label: l10n.qualification,
        prefixIcon: Icons.school_outlined,
      ),
      items: <DropdownMenuItem<String>>[
        DropdownMenuItem(
          value: WorkerQualification.technician.id,
          child: Text(l10n.technician),
        ),
        DropdownMenuItem(
          value: WorkerQualification.master.id,
          child: Text(l10n.masterCraftsman),
        ),
      ],
      onChanged: (String? value) {
        setState(() {
          _qualification = value ?? WorkerQualification.technician.id;
        });
      },
    );
  }

  Widget _zoneField(KitL10n l10n) {
    const List<String> ranges = <String>[
      '5',
      '10',
      '20',
      '50',
      '100',
    ];
    return DropdownButtonFormField<String>(
      initialValue: _zoneRange,
      decoration: kitInputDecoration(
        label: l10n.serviceZoneUpTo,
        prefixIcon: Icons.location_searching_outlined,
      ),
      items: ranges
          .map(
            (String range) => DropdownMenuItem<String>(
              value: range,
              child: Text('$range km'),
            ),
          )
          .toList(),
      onChanged: (String? value) => setState(() => _zoneRange = value ?? '50'),
    );
  }

  Widget _nicheField(KitL10n l10n) {
    final bool isGerman = l10n.isGerman;
    final List<WorkerNiche> sorted = WorkerNiche.values.toList()
      ..sort(
        (WorkerNiche a, WorkerNiche b) => a
            .title(isGerman)
            .toLowerCase()
            .compareTo(b.title(isGerman).toLowerCase()),
      );

    return FormField<Set<WorkerNiche>>(
      initialValue: _niches,
      validator: (_) {
        if (_niches.isEmpty) return l10n.fieldRequired(l10n.industry);
        return null;
      },
      builder: (FormFieldState<Set<WorkerNiche>> field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RawAutocomplete<WorkerNiche>(
              textEditingController: _nicheSearch,
              focusNode: _nicheFocus,
              displayStringForOption: (WorkerNiche niche) =>
                  niche.title(isGerman),
              optionsBuilder: (TextEditingValue value) {
                final String query = value.text.trim().toLowerCase();
                return sorted.where((WorkerNiche niche) {
                  if (_niches.contains(niche)) return false;
                  if (query.isEmpty) return true;
                  return niche.title(isGerman).toLowerCase().contains(query);
                });
              },
              onSelected: (WorkerNiche niche) {
                setState(() {
                  _niches.add(niche);
                  field.didChange(Set<WorkerNiche>.from(_niches));
                  _nicheSearch.clear();
                });
              },
              fieldViewBuilder:
                  (
                    BuildContext context,
                    TextEditingController controller,
                    FocusNode focusNode,
                    VoidCallback onSubmitted,
                  ) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: kitInputDecoration(
                        label: l10n.industry,
                        prefixIcon: Icons.work_outline,
                      ).copyWith(
                        errorText: field.errorText,
                        suffixIcon: const Icon(Icons.search),
                      ),
                      onSubmitted: (_) => onSubmitted(),
                    );
                  },
              optionsViewBuilder:
                  (
                    BuildContext context,
                    void Function(WorkerNiche) onSelected,
                    Iterable<WorkerNiche> options,
                  ) {
                    final List<WorkerNiche> optionList = options.toList();
                    if (optionList.isEmpty) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4,
                        color: KitColors.white,
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxHeight: 240,
                            maxWidth: 420,
                          ),
                          child: ListView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: optionList.length,
                            itemBuilder: (BuildContext context, int index) {
                              final WorkerNiche niche = optionList[index];
                              return ListTile(
                                dense: true,
                                leading: Icon(niche.icon, color: KitColors.primary),
                                title: Text(niche.title(isGerman)),
                                onTap: () => onSelected(niche),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
            ),
            if (_niches.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: sorted
                    .where(_niches.contains)
                    .map((WorkerNiche niche) {
                      return InputChip(
                        avatar: Icon(
                          niche.icon,
                          size: 16,
                          color: KitColors.primary,
                        ),
                        label: Text(niche.title(isGerman)),
                        onDeleted: () {
                          setState(() {
                            _niches.remove(niche);
                            field.didChange(Set<WorkerNiche>.from(_niches));
                          });
                        },
                      );
                    })
                    .toList(),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _pdfField({
    required String label,
    required _PickedPdf? file,
    required void Function(_PickedPdf file) onPicked,
    bool required = false,
  }) {
    final KitL10n l10n = _l10n;
    return FormField<_PickedPdf>(
      initialValue: file,
      validator: required
          ? (_) => file == null ? l10n.tradeLicenseRequired : null
          : null,
      builder: (FormFieldState<_PickedPdf> field) {
        return InkWell(
          onTap: () async {
            final FilePickerResult? result = await FilePicker.platform.pickFiles(
              type: FileType.custom,
              allowedExtensions: <String>['pdf'],
              withData: true,
            );
            final PlatformFile? picked = result?.files.single;
            final Uint8List? bytes = picked?.bytes;
            if (picked == null || bytes == null) return;
            final _PickedPdf pdf = _PickedPdf(name: picked.name, bytes: bytes);
            setState(() => onPicked(pdf));
            field.didChange(pdf);
          },
          borderRadius: BorderRadius.circular(16),
          child: InputDecorator(
            isEmpty: file == null,
            decoration: kitInputDecoration(
              label: label,
              prefixIcon: Icons.picture_as_pdf_outlined,
            ).copyWith(errorText: field.errorText),
            child: file == null
                ? const SizedBox(height: 24)
                : Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        );
      },
    );
  }
}
