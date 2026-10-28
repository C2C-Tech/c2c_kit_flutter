import 'dart:io';

import 'package:c2c_kit_flutter/src/legal/legal_document_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = LegalDocumentParser();

  test('parses German privacy with expected section titles', () {
    final raw = File('assets/legal/privacy_de.txt').readAsStringSync();
    final blocks = parser.parse(raw);
    final titles = blocks
        .where((b) =>
            b.kind == LegalBlockKind.sectionTitle ||
            b.kind == LegalBlockKind.partBanner)
        .map((b) => b.text)
        .toList();
    expect(titles, contains('1. EINLEITUNG'));
    expect(titles, contains('2. VERANTWORTLICHER'));
    expect(titles, contains('19. KONTAKT'));
    expect(blocks.where((b) => b.kind == LegalBlockKind.paragraph).length,
        greaterThan(10));
    expect(blocks.where((b) => b.kind == LegalBlockKind.bullet).length,
        greaterThan(20));
  });

  test('parses English terms with annex banners', () {
    final raw = File('assets/legal/terms_en.txt').readAsStringSync();
    final blocks = parser.parse(raw);
    final banners = blocks
        .where((b) => b.kind == LegalBlockKind.partBanner)
        .map((b) => b.text)
        .toList();
    expect(banners.any((t) => t.contains('PART A')), isTrue);
    expect(banners.any((t) => t.contains('ANNEX 1')), isTrue);
    expect(banners.any((t) => t.contains('ANNEX 5')), isTrue);
  });

  test('German privacy asset is byte-identical to source privacy.txt', () {
    final a = File('privacy.txt').readAsBytesSync();
    final b = File('assets/legal/privacy_de.txt').readAsBytesSync();
    expect(a, equals(b));
  });

  test('German terms asset is byte-identical to source AGB.txt', () {
    final a = File('AGB.txt').readAsBytesSync();
    final b = File('assets/legal/terms_de.txt').readAsBytesSync();
    expect(a, equals(b));
  });
}
