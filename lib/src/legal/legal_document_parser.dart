/// Parses structured legal `.txt` documents into typed blocks.
///
/// Supports the separator style used in the source privacy / AGB files:
/// lines of `----`, `====`, or `####` framing section titles.
library;

enum LegalBlockKind {
  partBanner,
  sectionTitle,
  subHeading,
  paragraph,
  bullet,
  numbered,
  preformatted,
}

class LegalBlock {
  const LegalBlock(this.kind, this.text);

  final LegalBlockKind kind;
  final String text;
}

class LegalDocumentParser {
  const LegalDocumentParser();

  static final RegExp _sep = RegExp(r'^[=#\-]{8,}\s*$');
  static final RegExp _subHeading = RegExp(
    r'^(§\s*\d+\b|A\d+\.\d+\b|\d+\.\d+\b)\s',
  );
  static final RegExp _bullet = RegExp(r'^[•·]\s+');
  static final RegExp _dashBullet = RegExp(r'^[-–]\s+\S');
  static final RegExp _numbered = RegExp(r'^\d+\.\s+\S');
  static final RegExp _lettered = RegExp(r'^[a-d]\)\s+');
  static final RegExp _definition = RegExp(
    r'^[„"“][^„"“]+[“"”]\s*=|^"[^"]+"\s*=',
  );

  List<LegalBlock> parse(String raw) {
    final List<String> lines = raw.replaceAll('\r\n', '\n').split('\n');
    final List<_RawSection> sections = _splitSections(lines);
    final List<LegalBlock> out = <LegalBlock>[];

    for (final _RawSection section in sections) {
      if (section.title != null && section.title!.isNotEmpty) {
        out.add(
          LegalBlock(
            _isPartBanner(section.title!)
                ? LegalBlockKind.partBanner
                : LegalBlockKind.sectionTitle,
            section.title!,
          ),
        );
      }
      out.addAll(_parseBody(section.bodyLines));
    }
    return out;
  }

  bool _isPartBanner(String title) {
    final String u = title.toUpperCase();
    return u.contains('TEIL ') ||
        u.contains('PART ') ||
        u.contains('ANLAGE ') ||
        u.contains('ANNEX ') ||
        u.contains('ANHANG') ||
        u.contains('APPENDIX') ||
        u.contains('INHALTS') ||
        u.contains('TABLE OF CONTENTS');
  }

  List<_RawSection> _splitSections(List<String> lines) {
    final List<_RawSection> sections = <_RawSection>[];
    final List<String> preamble = <String>[];
    var i = 0;

    while (i < lines.length) {
      if (!_sep.hasMatch(lines[i].trim())) {
        preamble.add(lines[i]);
        i++;
        continue;
      }

      // Opening separator
      i++;
      while (i < lines.length && lines[i].trim().isEmpty) {
        i++;
      }
      final StringBuffer title = StringBuffer();
      while (i < lines.length &&
          lines[i].trim().isNotEmpty &&
          !_sep.hasMatch(lines[i].trim())) {
        if (title.isNotEmpty) title.write(' ');
        title.write(lines[i].trim());
        i++;
      }
      while (i < lines.length && lines[i].trim().isEmpty) {
        i++;
      }
      if (i < lines.length && _sep.hasMatch(lines[i].trim())) {
        i++; // closing separator
      }

      final List<String> body = <String>[];
      while (i < lines.length && !_sep.hasMatch(lines[i].trim())) {
        body.add(lines[i]);
        i++;
      }

      if (preamble.any((String l) => l.trim().isNotEmpty)) {
        sections.add(_RawSection(null, List<String>.from(preamble)));
        preamble.clear();
      }
      sections.add(_RawSection(title.toString().trim(), body));
    }

    if (preamble.any((String l) => l.trim().isNotEmpty)) {
      sections.add(_RawSection(null, preamble));
    }
    return sections;
  }

  List<LegalBlock> _parseBody(List<String> lines) {
    final List<LegalBlock> out = <LegalBlock>[];
    var i = 0;

    while (i < lines.length) {
      final String raw = lines[i];
      final String trimmed = raw.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      if (_subHeading.hasMatch(trimmed) && trimmed.length <= 140) {
        out.add(LegalBlock(LegalBlockKind.subHeading, trimmed));
        i++;
        continue;
      }

      if (_bullet.hasMatch(trimmed) || _dashBullet.hasMatch(trimmed)) {
        final _Joined j = _joinItem(lines, i, stripPrefix: true);
        out.add(LegalBlock(LegalBlockKind.bullet, j.text));
        i = j.nextIndex;
        continue;
      }

      if (_lettered.hasMatch(trimmed)) {
        final _Joined j = _joinItem(lines, i);
        out.add(LegalBlock(LegalBlockKind.bullet, j.text));
        i = j.nextIndex;
        continue;
      }

      if (_numbered.hasMatch(trimmed) && !_subHeading.hasMatch(trimmed)) {
        final _Joined j = _joinItem(lines, i);
        out.add(LegalBlock(LegalBlockKind.numbered, j.text));
        i = j.nextIndex;
        continue;
      }

      if (_definition.hasMatch(trimmed) ||
          trimmed.contains('|') ||
          (trimmed.startsWith('"') && trimmed.contains('=')) ||
          (trimmed.startsWith('„') && trimmed.contains('='))) {
        final _Joined j = _joinPre(lines, i);
        out.add(LegalBlock(LegalBlockKind.preformatted, j.text));
        i = j.nextIndex;
        continue;
      }

      final _Joined j = _joinParagraph(lines, i);
      if (j.text.isNotEmpty) {
        out.add(LegalBlock(LegalBlockKind.paragraph, j.text));
      }
      i = j.nextIndex;
    }

    return out;
  }

  bool _isItemStart(String trimmed) {
    if (trimmed.isEmpty) return true;
    if (_bullet.hasMatch(trimmed) || _dashBullet.hasMatch(trimmed)) {
      return true;
    }
    if (_lettered.hasMatch(trimmed)) return true;
    if (_subHeading.hasMatch(trimmed) && trimmed.length <= 140) return true;
    if (_numbered.hasMatch(trimmed) && !_subHeading.hasMatch(trimmed)) {
      return true;
    }
    if (_definition.hasMatch(trimmed)) return true;
    return false;
  }

  _Joined _joinItem(
    List<String> lines,
    int start, {
    bool stripPrefix = false,
  }) {
    final StringBuffer buf = StringBuffer();
    var i = start;
    while (i < lines.length) {
      final String raw = lines[i];
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) break;
      if (i > start) {
        if (_isItemStart(trimmed) && !raw.startsWith(' ')) break;
        // Indented continuation or soft wrap
        if (!raw.startsWith(' ') &&
            !raw.startsWith('\t') &&
            _isItemStart(trimmed)) {
          break;
        }
        if (!raw.startsWith(' ') &&
            !raw.startsWith('\t') &&
            trimmed.isNotEmpty &&
            _looksLikeFreshParagraph(lines[i - 1], trimmed)) {
          break;
        }
      }
      String piece = trimmed;
      if (i == start && stripPrefix) {
        piece = piece
            .replaceFirst(_bullet, '')
            .replaceFirst(RegExp(r'^[-–]\s+'), '');
      }
      if (buf.isNotEmpty) buf.write(' ');
      buf.write(piece);
      i++;
    }
    return _Joined(
      buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim(),
      i,
    );
  }

  _Joined _joinParagraph(List<String> lines, int start) {
    final StringBuffer buf = StringBuffer();
    var i = start;
    while (i < lines.length) {
      final String raw = lines[i];
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) break;
      if (i > start && _isItemStart(trimmed) && !raw.startsWith(' ')) {
        break;
      }
      if (i > start &&
          !raw.startsWith(' ') &&
          !raw.startsWith('\t') &&
          _looksLikeFreshParagraph(lines[i - 1], trimmed)) {
        // Soft wraps in source are ~70 chars; only break on clear new para.
        final String prev = lines[i - 1].trimRight();
        if (prev.length < 55 && RegExp(r'[.!?]$').hasMatch(prev.trim())) {
          break;
        }
        if (prev.length < 55 && !RegExp(r'[,;:–\-]$').hasMatch(prev.trim())) {
          // Short previous line ending a sentence → new paragraph
          if (RegExp(r'[.!?]$').hasMatch(prev.trim())) break;
        }
      }
      if (buf.isNotEmpty) buf.write(' ');
      buf.write(trimmed);
      i++;
    }
    return _Joined(
      buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim(),
      i,
    );
  }

  _Joined _joinPre(List<String> lines, int start) {
    final StringBuffer buf = StringBuffer();
    var i = start;
    while (i < lines.length) {
      final String raw = lines[i];
      final String trimmed = raw.trimRight();
      if (trimmed.trim().isEmpty) break;
      if (i > start) {
        if (_subHeading.hasMatch(trimmed.trim()) &&
            trimmed.trim().length <= 140) {
          break;
        }
        if (_bullet.hasMatch(trimmed.trim())) break;
        // Keep indented definition continuations and table rows
        final bool keep = raw.startsWith(' ') ||
            raw.startsWith('\t') ||
            trimmed.contains('|') ||
            trimmed.trim().startsWith('=') ||
            (buf.toString().contains('=') &&
                !RegExp(r'^[A-ZÄÖÜ(]').hasMatch(trimmed.trim()));
        if (!keep &&
            !trimmed.contains('|') &&
            !_definition.hasMatch(trimmed.trim())) {
          break;
        }
      }
      if (buf.isNotEmpty) buf.write('\n');
      buf.write(trimmed.trimRight());
      i++;
    }
    return _Joined(buf.toString().trimRight(), i);
  }

  bool _looksLikeFreshParagraph(String prevRaw, String nextTrimmed) {
    final String prev = prevRaw.trimRight();
    if (prev.endsWith(',') ||
        prev.endsWith(';') ||
        prev.endsWith(':') ||
        prev.endsWith('–') ||
        prev.endsWith('-') ||
        prev.endsWith('/')) {
      return false;
    }
    // Soft wrap: previous line is long → continue
    if (prev.length >= 55) return false;
    if (!RegExp(r'[.!?]$').hasMatch(prev.trim())) return false;
    return nextTrimmed.isNotEmpty &&
        nextTrimmed[0].toUpperCase() == nextTrimmed[0];
  }
}

class _RawSection {
  const _RawSection(this.title, this.bodyLines);

  final String? title;
  final List<String> bodyLines;
}

class _Joined {
  const _Joined(this.text, this.nextIndex);

  final String text;
  final int nextIndex;
}
