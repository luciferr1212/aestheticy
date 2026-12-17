import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/library/text/cp1256_table.dart';
import 'package:aestheticy/library/text/tag_encoding_repair.dart';

void main() {
  group('cp1256_table integrity', () {
    test('has exactly 128 entries and passes required Arabic spot checks', () {
      expect(kCp1256HighBytes.length, equals(128));
      expect(kCp1256HighBytes[0xC7 - 0x80], equals(0x0627)); // ا
      expect(kCp1256HighBytes[0xE3 - 0x80], equals(0x0645)); // م
      expect(kCp1256HighBytes[0xDF - 0x80], equals(0x0643)); // ك
      expect(kCp1256HighBytes[0xD1 - 0x80], equals(0x0631)); // ر
    });
  });

  group('TagEncodingRepair', () {
    late Map<int, int> unicodeToCp1256Byte;

    setUpAll(() {
      unicodeToCp1256Byte = <int, int>{};
      for (var i = 0; i < kCp1256HighBytes.length; i++) {
        final cp = kCp1256HighBytes[i];
        if (cp != 0xFFFD) {
          unicodeToCp1256Byte[cp] = 0x80 + i;
        }
      }
    });

    List<int> encodeCp1256(String text) {
      final out = <int>[];
      for (final rune in text.runes) {
        if (rune < 0x80) {
          out.add(rune);
        } else {
          final b = unicodeToCp1256Byte[rune];
          if (b == null) {
            throw ArgumentError('Unmappable codepoint U+${rune.toRadixString(16)}');
          }
          out.add(b);
        }
      }
      return out;
    }

    String garbleAsLatin1(List<int> bytes) => latin1.decode(bytes);

    test('repairs programmatic CP1256-encoded Arabic strings decoded as Latin-1',
        () {
      const samples = [
        'محمد عبد الوهاب',
        'أم كلثوم',
        'فيروز',
        'ليلة حب',
        'أنت عمري',
        'Track 01 - تملى معاك',
      ];

      for (final original in samples) {
        final garbled = garbleAsLatin1(encodeCp1256(original));
        final result = TagEncodingRepair.tryRepair(garbled);
        expect(result.kind, equals(RepairKind.cp1256), reason: 'sample=$original');
        expect(result.text, equals(original));
        expect(result.isRepaired, isTrue);
      }

      // Iconic ID3v1 garbled sample from specification.
      const classicGarbled = 'ãÍãÏ ÚÈÏ ÇáæåÇÈ';
      final classic = TagEncodingRepair.tryRepair(classicGarbled);
      expect(classic.kind, equals(RepairKind.cp1256));
      expect(classic.text, equals('محمد عبد الوهاب'));
    });

    test('maps CP1252 0x80-0x9F smart chars back to raw CP1256 bytes', () {
      // 0x8E (ژ -> U+017D Ž), 0xC7 (ا), 0xDF (ك), 0xD1 (ر), 0xE3 (م).
      const cp1252Garbled = '\u017D\u00C7\u00DF\u00D1\u00E3'; // ŽÇßÑã
      final result = TagEncodingRepair.tryRepair(cp1252Garbled);
      expect(result.kind, equals(RepairKind.cp1256));
      expect(result.text, equals('ژاكرم'));
    });

    test('repairs strict UTF-8 mojibake decoded as Latin-1', () {
      const utf8Samples = [
        'Café Crème',
        'Été à Paris',
        'Mötley Crüe',
        'محمد عبد الوهاب',
      ];

      for (final original in utf8Samples) {
        final mojibake = garbleAsLatin1(utf8.encode(original));
        final result = TagEncodingRepair.tryRepair(mojibake);
        expect(result.kind, equals(RepairKind.utf8), reason: 'sample=$original');
        expect(result.text, equals(original));
        expect(result.isRepaired, isTrue);
      }

      final classic = TagEncodingRepair.tryRepair('CafÃ© CrÃ¨me');
      expect(classic.kind, equals(RepairKind.utf8));
      expect(classic.text, equals('Café Crème'));
    });

    test('rejects false positives (Western diacritics, Turkish, Arabic, Japanese)',
        () {
      const cleanSamples = [
        // French
        'Été à Paris',
        'Cœur de pirate',
        "Déjà Vu - L'Amour retrouvé",
        // German
        'Über den Wolken',
        'Frühlingsgefühle',
        'Größenwahn und Vergnügen',
        // Spanish
        'Canción del Mariachi',
        'Año Nuevo en España',
        'El Niño Jesús y Sofía',
        // Turkish
        'Şarkılar Seni Söyler',
        'İstanbul Hatırası',
        'Ağlama Değmez Hayat',
        // Mixed iconic names
        'Beyoncé',
        'Mötley Crüe',
        'Beyoncé & Mötley Crüe',
        // Real Unicode Arabic & Japanese
        'محمد عبد الوهاب',
        'أم كلثوم — أنت عمري',
        '千本桜',
        '君の名は。',
        // Short / plain ASCII / below high-byte threshold
        '',
        'Track 01',
        'Ã',
        'ÀÁ',
      ];

      for (final sample in cleanSamples) {
        final result = TagEncodingRepair.tryRepair(sample);
        expect(
          result.kind,
          equals(RepairKind.none),
          reason: 'Expected RepairKind.none for "$sample", got ${result.kind} -> "${result.text}"',
        );
        expect(result.text, equals(sample));
        expect(result.isRepaired, isFalse);
      }
    });

    test('B13: leaves Nordic/Western tags unchanged while repairing real CP1256 Arabic titles', () {
      const westernAndNordic = [
        'ÆØÅ',
        'ÅÄÖ',
        'Täällä',
        'Päällä',
        'Säästö',
        'Beyoncé',
        'Mötley Crüe',
        'Björk',
        'Sigur Rós',
        'Müller',
      ];
      for (final tag in westernAndNordic) {
        final result = TagEncodingRepair.tryRepair(tag);
        expect(
          result.kind,
          equals(RepairKind.none),
          reason: 'Expected "$tag" to stay untouched, got ${result.kind} -> "${result.text}"',
        );
        expect(result.text, equals(tag));
      }

      const arabicTitles = [
        'سيرة الحب',
        'أغداً ألقاك',
        'دارت الأيام',
        'رسالة من تحت الماء',
        'مصر التي في خاطري',
      ];
      for (final title in arabicTitles) {
        final mojibake = garbleAsLatin1(encodeCp1256(title));
        final result = TagEncodingRepair.tryRepair(mojibake);
        expect(result.kind, equals(RepairKind.cp1256), reason: 'title=$title');
        expect(result.text, equals(title));
      }
    });

    test('B12: strict UTF-8 repair runs at >= 2 high bytes while single Ã stays untouched', () {
      final cafe = TagEncodingRepair.tryRepair('CafÃ©');
      expect(cafe.kind, equals(RepairKind.utf8));
      expect(cafe.text, equals('Café'));

      final eAcute = TagEncodingRepair.tryRepair('Ã©');
      expect(eAcute.kind, equals(RepairKind.utf8));
      expect(eAcute.text, equals('é'));

      final singleHigh = TagEncodingRepair.tryRepair('Ã');
      expect(singleHigh.kind, equals(RepairKind.none));
      expect(singleHigh.text, equals('Ã'));
    });
  });
}
