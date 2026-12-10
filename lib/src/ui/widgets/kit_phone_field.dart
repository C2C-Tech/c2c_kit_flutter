import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../constants/colors.dart';
import '../l10n/kit_l10n.dart';
import 'custom_text_field.dart';

/// National number grouped as 3-3-2-3-3-1, max 15 digits.
class KitPhoneField extends StatefulWidget {
  const KitPhoneField({
    super.key,
    required this.label,
    required this.l10n,
    required this.onChanged,
    this.showCountryCode = true,
    this.icon = Icons.phone_outlined,
    this.initialNationalNumber = '',
    this.validator,
  });

  final String label;
  final KitL10n l10n;
  final ValueChanged<String> onChanged;
  final bool showCountryCode;
  final IconData icon;
  final String initialNationalNumber;
  final String? Function(String?)? validator;

  @override
  State<KitPhoneField> createState() => _KitPhoneFieldState();
}

class _KitPhoneFieldState extends State<KitPhoneField> {
  static const int _maxDigits = 15;

  late _DialCode _country;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _country = _dialCodes.firstWhere((code) => code.iso2 == 'DE');
    final String digits = widget.initialNationalNumber.replaceAll(
      RegExp(r'\D'),
      '',
    );
    _controller = TextEditingController(text: _formatGrouped(digits));
    WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _digits => _controller.text.replaceAll(RegExp(r'\D'), '');

  String get _value {
    if (_digits.isEmpty) return '';
    if (!widget.showCountryCode) return _digits;
    return '+${_country.dial}$_digits';
  }

  void _emit() => widget.onChanged(_value);

  Future<void> _pickCountry() async {
    final bool isGerman = widget.l10n.isGerman;
    final TextEditingController search = TextEditingController();
    final _DialCode? selected = await showModalBottomSheet<_DialCode>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KitColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final String query = search.text.trim().toLowerCase();
            final List<_DialCode> filtered = _dialCodes.where((code) {
              if (query.isEmpty) return true;
              return code.name(isGerman).toLowerCase().contains(query) ||
                  code.dial.contains(query) ||
                  code.iso2.toLowerCase().contains(query);
            }).toList();
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.72,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: KitColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        controller: search,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: widget.l10n.search,
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: KitColors.background,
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
                        itemBuilder: (BuildContext context, int index) {
                          final _DialCode country = filtered[index];
                          return ListTile(
                            title: Text(country.name(isGerman)),
                            trailing: Text(
                              '+${country.dial}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: KitColors.primary,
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
    search.dispose();
    if (selected == null || !mounted) return;
    setState(() => _country = selected);
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      keyboardType: TextInputType.phone,
      inputFormatters: <TextInputFormatter>[
        _GroupedDigitsFormatter(_maxDigits),
      ],
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: KitColors.textPrimary,
      ),
      validator:
          widget.validator ??
          (String? value) {
            if (_digits.isEmpty) return widget.l10n.phoneNumberRequired;
            return null;
          },
      onChanged: (_) => _emit(),
      decoration: kitInputDecoration(
        label: widget.label,
        prefixIcon: widget.showCountryCode ? null : widget.icon,
      ).copyWith(
        prefixIcon: widget.showCountryCode
            ? InkWell(
                onTap: _pickCountry,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12, right: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.icon, color: KitColors.primary, size: 20),
                      const SizedBox(width: 6),
                      Text(
                        '+${_country.dial}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: KitColors.primary,
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down,
                        color: KitColors.primary,
                      ),
                    ],
                  ),
                ),
              )
            : null,
        prefixIconConstraints: widget.showCountryCode
            ? const BoxConstraints(minWidth: 0, minHeight: 0)
            : null,
      ),
    );
  }
}

int _groupSize(int groupIndex) => groupIndex == 2 ? 2 : 3;

String _formatGrouped(String digits) {
  final StringBuffer buffer = StringBuffer();
  var start = 0;
  var groupIndex = 0;
  while (start < digits.length) {
    final int end = (start + _groupSize(groupIndex)).clamp(0, digits.length);
    if (groupIndex > 0) buffer.write(' ');
    buffer.write(digits.substring(start, end));
    start = end;
    groupIndex++;
  }
  return buffer.toString();
}

class _GroupedDigitsFormatter extends TextInputFormatter {
  const _GroupedDigitsFormatter(this.maxDigits);

  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String text = newValue.text;
    final int cursor = newValue.selection.end.clamp(0, text.length);
    final int digitsBeforeCursor = text
        .substring(0, cursor)
        .replaceAll(RegExp(r'\D'), '')
        .length;
    String digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > maxDigits) digits = digits.substring(0, maxDigits);
    final String formatted = _formatGrouped(digits);
    final int target = digitsBeforeCursor.clamp(0, digits.length);
    var seen = 0;
    var offset = 0;
    while (offset < formatted.length && seen < target) {
      if (RegExp(r'\d').hasMatch(formatted[offset])) seen++;
      offset++;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

class _DialCode {
  const _DialCode(this.iso2, this.dial, this.nameEn, this.nameDe);

  final String iso2;
  final String dial;
  final String nameEn;
  final String nameDe;

  String name(bool isGerman) => isGerman ? nameDe : nameEn;
}

const List<_DialCode> _dialCodes = <_DialCode>[
  _DialCode('DE', '49', 'Germany', 'Deutschland'),
  _DialCode('AT', '43', 'Austria', 'Österreich'),
  _DialCode('CH', '41', 'Switzerland', 'Schweiz'),
  _DialCode('NL', '31', 'Netherlands', 'Niederlande'),
  _DialCode('BE', '32', 'Belgium', 'Belgien'),
  _DialCode('FR', '33', 'France', 'Frankreich'),
  _DialCode('IT', '39', 'Italy', 'Italien'),
  _DialCode('ES', '34', 'Spain', 'Spanien'),
  _DialCode('PT', '351', 'Portugal', 'Portugal'),
  _DialCode('PL', '48', 'Poland', 'Polen'),
  _DialCode('CZ', '420', 'Czechia', 'Tschechien'),
  _DialCode('DK', '45', 'Denmark', 'Dänemark'),
  _DialCode('SE', '46', 'Sweden', 'Schweden'),
  _DialCode('NO', '47', 'Norway', 'Norwegen'),
  _DialCode('FI', '358', 'Finland', 'Finnland'),
  _DialCode('GB', '44', 'United Kingdom', 'Vereinigtes Königreich'),
  _DialCode('IE', '353', 'Ireland', 'Irland'),
  _DialCode('LU', '352', 'Luxembourg', 'Luxemburg'),
  _DialCode('TR', '90', 'Turkey', 'Türkei'),
  _DialCode('US', '1', 'United States', 'Vereinigte Staaten'),
  _DialCode('GR', '30', 'Greece', 'Griechenland'),
  _DialCode('HU', '36', 'Hungary', 'Ungarn'),
  _DialCode('RO', '40', 'Romania', 'Rumänien'),
  _DialCode('HR', '385', 'Croatia', 'Kroatien'),
];
