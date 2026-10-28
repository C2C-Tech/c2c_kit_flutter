import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../constants/colors.dart';
import '../../../constants/dimensions.dart';
import '../../legal/privacy_screen.dart';
import '../../legal/terms_and_condition.dart';
import '../l10n/kit_l10n.dart';
import 'kit_surface_card.dart';

/// Gated Privacy + Terms consent cards for the sign-up form.
///
/// Each checkbox stays disabled until the matching document has been opened.
class KitLegalConsent extends StatefulWidget {
  const KitLegalConsent({
    super.key,
    this.locale,
    this.onChanged,
  });

  /// When null, [KitL10n.defaultLocale] (German) is used.
  final Locale? locale;

  /// Called whenever acceptance state changes.
  final ValueChanged<bool>? onChanged;

  @override
  State<KitLegalConsent> createState() => KitLegalConsentState();
}

class KitLegalConsentState extends State<KitLegalConsent> {
  bool _privacyOpened = false;
  bool _termsOpened = false;
  bool _privacyAccepted = false;
  bool _termsAccepted = false;

  bool get bothAccepted => _privacyAccepted && _termsAccepted;

  KitL10n get _l10n => KitL10n(widget.locale);

  void _notify() => widget.onChanged?.call(bothAccepted);

  Future<void> _openPrivacy() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PrivacyPolicyScreen(locale: widget.locale),
      ),
    );
    if (!mounted) return;
    setState(() => _privacyOpened = true);
  }

  Future<void> _openTerms() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TermsAndConditionsScreen(locale: widget.locale),
      ),
    );
    if (!mounted) return;
    setState(() => _termsOpened = true);
  }

  void _togglePrivacy(bool? value) {
    if (!_privacyOpened || value == null) return;
    setState(() => _privacyAccepted = value);
    _notify();
  }

  void _toggleTerms(bool? value) {
    if (!_termsOpened || value == null) return;
    setState(() => _termsAccepted = value);
    _notify();
  }

  /// Branded dialog used when the user tries to continue without accepting.
  Future<void> showRequiredDialog(BuildContext context) {
    final KitL10n l10n = _l10n;
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: KitColors.surface,
          surfaceTintColor: KitColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radius16),
          ),
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: KitColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  size: 20,
                  color: KitColors.primary,
                ),
              ),
              const SizedBox(width: AppDimensions.spacing12),
              Expanded(
                child: Text(
                  l10n.legalConsentRequiredTitle,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: KitColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            l10n.legalConsentRequiredBody,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              height: 1.45,
              color: KitColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                l10n.verstanden,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  color: KitColors.primary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final KitL10n l10n = _l10n;

    return KitFormSection(
      title: l10n.legalSectionTitle,
      child: Column(
        children: [
          _ConsentCard(
            icon: Icons.shield_outlined,
            title: l10n.privacyShort,
            opened: _privacyOpened,
            accepted: _privacyAccepted,
            l10n: l10n,
            onOpen: _openPrivacy,
            onToggle: _togglePrivacy,
          ),
          const SizedBox(height: AppDimensions.spacing12),
          _ConsentCard(
            icon: Icons.description_outlined,
            title: l10n.termsShort,
            opened: _termsOpened,
            accepted: _termsAccepted,
            l10n: l10n,
            onOpen: _openTerms,
            onToggle: _toggleTerms,
          ),
        ],
      ),
    );
  }
}

class _ConsentCard extends StatefulWidget {
  const _ConsentCard({
    required this.icon,
    required this.title,
    required this.opened,
    required this.accepted,
    required this.l10n,
    required this.onOpen,
    required this.onToggle,
  });

  final IconData icon;
  final String title;
  final bool opened;
  final bool accepted;
  final KitL10n l10n;
  final VoidCallback onOpen;
  final ValueChanged<bool?> onToggle;

  @override
  State<_ConsentCard> createState() => _ConsentCardState();
}

class _ConsentCardState extends State<_ConsentCard> {
  Key? _unlockAnimKey;

  @override
  void didUpdateWidget(covariant _ConsentCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.opened && widget.opened) {
      _unlockAnimKey = UniqueKey();
    }
  }

  String get _subtitle {
    if (widget.accepted) return widget.l10n.legalConsentAccepted;
    if (widget.opened) return widget.l10n.legalConsentTapToAccept;
    return widget.l10n.legalConsentTapToRead;
  }

  @override
  Widget build(BuildContext context) {
    final bool opened = widget.opened;
    final bool accepted = widget.accepted;
    final Color accent = accepted ? KitColors.teal : KitColors.primary;
    final Color borderColor = accepted
        ? KitColors.teal.withValues(alpha: 0.35)
        : KitColors.border.withValues(alpha: 0.7);
    final Color fillColor = accepted
        ? KitColors.teal.withValues(alpha: 0.06)
        : KitColors.surface;

    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(AppDimensions.radius12),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.spacing12,
          vertical: AppDimensions.spacing12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onOpen,
                  borderRadius: BorderRadius.circular(AppDimensions.radius8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(widget.icon, size: 20, color: accent),
                      ),
                      const SizedBox(width: AppDimensions.spacing12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: KitColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _subtitle,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: accepted
                                    ? KitColors.teal
                                    : KitColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!opened)
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: KitColors.textHint,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppDimensions.spacing8),
            _StyledCheckbox(
              enabled: opened,
              value: accepted,
              onChanged: widget.onToggle,
            ),
          ],
        ),
      ),
    );

    final Key? unlockKey = _unlockAnimKey;
    if (unlockKey != null) {
      card = card
          .animate(key: unlockKey)
          .scale(
            begin: const Offset(0.98, 0.98),
            end: const Offset(1, 1),
            duration: 280.ms,
            curve: Curves.easeOutBack,
          )
          .fadeIn(duration: 200.ms);
    }

    return card;
  }
}

class _StyledCheckbox extends StatelessWidget {
  const _StyledCheckbox({
    required this.enabled,
    required this.value,
    required this.onChanged,
  });

  final bool enabled;
  final bool value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final Color borderColor = !enabled
        ? KitColors.border
        : value
            ? KitColors.primary
            : KitColors.primary;
    final Color fillColor = value ? KitColors.primary : Colors.transparent;

    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? () => onChanged(!value) : null,
          borderRadius: BorderRadius.circular(6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: borderColor, width: 1.5),
            ),
            child: value
                ? const Icon(Icons.check_rounded, size: 16, color: KitColors.white)
                : null,
          ),
        ),
      ),
    );
  }
}
