import 'package:flutter/material.dart';

import '../ui/l10n/kit_l10n.dart';
import 'legal_document_widgets.dart';

class TermsAndConditionsScreen extends StatelessWidget {
  const TermsAndConditionsScreen({super.key, this.locale});

  /// When null, [KitL10n.defaultLocale] (German) is used.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    final KitL10n l10n = KitL10n(locale);

    return LegalDocumentScaffold(
      title: l10n.termsAndConditions,
      assetKey: KitLegalAssets.terms(l10n.isGerman),
      mastheadLabel: l10n.termsMasthead,
      mastheadIcon: Icons.description_outlined,
    );
  }
}
