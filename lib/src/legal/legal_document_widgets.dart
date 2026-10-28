import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../constants/colors.dart';
import '../../constants/dimensions.dart';
import '../../constants/extras.dart';
import '../ui/widgets/custom_app_bar.dart';
import 'legal_document_parser.dart';

/// Package asset keys for legal source documents (DE verbatim / EN prepared).
abstract final class KitLegalAssets {
  static const String package = 'c2c_kit_flutter';

  static String privacy(bool german) => german
      ? 'packages/$package/assets/legal/privacy_de.txt'
      : 'packages/$package/assets/legal/privacy_en.txt';

  static String terms(bool german) => german
      ? 'packages/$package/assets/legal/terms_de.txt'
      : 'packages/$package/assets/legal/terms_en.txt';

  static Future<String> load(String assetKey) =>
      rootBundle.loadString(assetKey);
}

/// Editorial legal reader — continuous reading column, C2C blue ink, no cards.
class LegalDocumentScaffold extends StatefulWidget {
  const LegalDocumentScaffold({
    super.key,
    required this.title,
    required this.assetKey,
    required this.mastheadLabel,
    this.mastheadIcon = Icons.menu_book_outlined,
  });

  final String title;
  final String assetKey;
  final String mastheadLabel;
  final IconData mastheadIcon;

  @override
  State<LegalDocumentScaffold> createState() => _LegalDocumentScaffoldState();
}

class _LegalDocumentScaffoldState extends State<LegalDocumentScaffold> {
  final ScrollController _scroll = ScrollController();
  late final Future<List<LegalBlock>> _document;

  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _document = _load();
    _scroll.addListener(_onScroll);
  }

  Future<List<LegalBlock>> _load() async {
    final String raw = await KitLegalAssets.load(widget.assetKey);
    return const LegalDocumentParser().parse(raw);
  }

  void _onScroll() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final double max = _scroll.position.maxScrollExtent;
    final double next = max <= 0 ? 0 : (_scroll.offset / max).clamp(0.0, 1.0);
    if ((next - _progress).abs() > 0.002) {
      setState(() => _progress = next);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double pad = AppDimensions.contentPadding(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: CustomAppBar(title: widget.title),
      body: Column(
        children: [
          _ReadingProgress(value: _progress),
          Expanded(
            child: FutureBuilder<List<LegalBlock>>(
              future: _document,
              builder: (
                BuildContext context,
                AsyncSnapshot<List<LegalBlock>> snap,
              ) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(color: KitColors.primary),
                  );
                }
                if (snap.hasError || snap.data == null) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.all(pad),
                      child: Text(
                        snap.error?.toString() ?? 'Document unavailable',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color: KitColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                }

                final List<LegalBlock> blocks = snap.data!;
                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: RawScrollbar(
                        controller: _scroll,
                        thumbVisibility: true,
                        thickness: 3,
                        radius: const Radius.circular(8),
                        thumbColor: KitColors.primary.withValues(alpha: 0.35),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: ListView(
                            controller: _scroll,
                            padding: EdgeInsets.fromLTRB(
                              pad,
                              AppDimensions.spacing20,
                              pad,
                              AppDimensions.spacing48,
                            ),
                            children: [
                              _DocumentMasthead(
                                icon: widget.mastheadIcon,
                                label: widget.mastheadLabel,
                                title: widget.title,
                              )
                                  .animate()
                                  .fadeIn(duration: AppDurations.fast)
                                  .moveY(
                                    begin: 8,
                                    end: 0,
                                    duration: AppDurations.normal,
                                    curve: Curves.easeOutCubic,
                                  ),
                              const SizedBox(height: AppDimensions.spacing24),
                              ..._buildBlocks(blocks),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBlocks(List<LegalBlock> blocks) {
    final List<Widget> widgets = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final LegalBlock block = blocks[i];
      widgets.add(
        Padding(
          padding: EdgeInsets.only(
            bottom: switch (block.kind) {
              LegalBlockKind.partBanner => 20,
              LegalBlockKind.sectionTitle => 14,
              LegalBlockKind.subHeading => 8,
              LegalBlockKind.paragraph => 12,
              LegalBlockKind.bullet => 8,
              LegalBlockKind.numbered => 8,
              LegalBlockKind.preformatted => 12,
            },
          ),
          child: _LegalBlockView(block: block),
        ),
      );
    }
    return widgets;
  }
}

class _ReadingProgress extends StatelessWidget {
  const _ReadingProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 3,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFFE2E8F0)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [KitColors.primary, KitColors.teal],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentMasthead extends StatelessWidget {
  const _DocumentMasthead({
    required this.icon,
    required this.label,
    required this.title,
  });

  final IconData icon;
  final String label;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 22,
              decoration: BoxDecoration(
                color: KitColors.teal,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Icon(icon, size: 18, color: KitColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                  color: KitColors.primary.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: KitColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 1,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                KitColors.primary.withValues(alpha: 0.55),
                KitColors.teal.withValues(alpha: 0.25),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegalBlockView extends StatelessWidget {
  const _LegalBlockView({required this.block});

  final LegalBlock block;

  @override
  Widget build(BuildContext context) {
    switch (block.kind) {
      case LegalBlockKind.partBanner:
        return _PartBanner(text: block.text);
      case LegalBlockKind.sectionTitle:
        return _SectionTitle(text: block.text);
      case LegalBlockKind.subHeading:
        return Text(
          block.text,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            height: 1.4,
            color: KitColors.textPrimary,
          ),
        );
      case LegalBlockKind.paragraph:
        return Text(
          block.text,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.72,
            color: Color(0xFF334155),
          ),
        );
      case LegalBlockKind.bullet:
        return _BulletRow(text: block.text);
      case LegalBlockKind.numbered:
        return Text(
          block.text,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.72,
            color: Color(0xFF334155),
          ),
        );
      case LegalBlockKind.preformatted:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: KitColors.primaryMuted.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(10),
            border: Border(
              left: BorderSide(
                color: KitColors.primary.withValues(alpha: 0.45),
                width: 3,
              ),
            ),
          ),
          child: Text(
            block.text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              height: 1.55,
              color: KitColors.textPrimary,
            ),
          ),
        );
    }
  }
}

class _PartBanner extends StatelessWidget {
  const _PartBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [KitColors.primary, KitColors.darkBlue],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.35,
          color: KitColors.white,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 3,
              decoration: BoxDecoration(
                color: KitColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: KitColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: KitColors.teal,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w400,
              height: 1.68,
              color: Color(0xFF334155),
            ),
          ),
        ),
      ],
    );
  }
}
