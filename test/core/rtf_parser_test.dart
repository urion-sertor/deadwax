import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RtfParser (SPEC Rule 6)', () {
    test('strips fonttbl, colortbl, and Cocoa RTF control words cleanly', () {
      const String cocoaRtf =
          r'{\rtf1\ansi\ansicpg1252\cocoartf1038\cocoasubrtf350'
          '\n'
          r'{\fonttbl\f0\fnil\fcharset0 OratorStd;}'
          '\n'
          r'{\colortbl;\red255\green255\blue255;}'
          '\n'
          r'\margl1440\margr1440\vieww10500\viewh8400\viewkind0'
          '\n'
          r'\pard\tx720\tx1440\ql\qnatural\pardirnatural'
          '\n\n'
          r'\f0\fs26 \cf0 liner note appreciation message for everyone. -artist }';

      expect(
        RtfParser.toPlainText(cocoaRtf),
        equals('liner note appreciation message for everyone. -artist'),
      );
    });

    test('decodes paragraph breaks, escaped punctuation, hex CP1252, and Unicode escapes', () {
      const String richRtf =
          r'{\rtf1\ansi\ansicpg1252'
          r'{\*\expandedcolortbl;;}'
          r'{\info{\author SecretMetadata}}'
          r"\pard First paragraph with caf\'e9 & rock\'92n\'92roll.\par "
          r'Second line\line with \emdash  dash, \{braces\}, \\slash, and \u9834? note.'
          r'}';

      final String plain = RtfParser.toPlainText(richRtf);
      expect(plain, isNot(contains('SecretMetadata')));
      expect(plain, isNot(contains('expandedcolortbl')));
      expect(
        plain,
        equals(
          'First paragraph with café & rock’n’roll.\n'
          'Second line\n'
          'with — dash, {braces}, \\slash, and ♪ note.',
        ),
      );
    });

    test('handles UTF-8 ansicpg65001 multi-byte hex sequences and plain-text passthrough', () {
      const String utf8Rtf =
          r"{\rtf1\ansi\ansicpg65001\pard M\'c3\'basica y dise\'c3\'b1o}";
      expect(RtfParser.toPlainText(utf8Rtf), equals('Música y diseño'));

      expect(
        RtfParser.toPlainText('  Just plain text notes\r\nLine 2  '),
        equals('Just plain text notes\nLine 2'),
      );
      expect(RtfParser.toPlainText('   '), isEmpty);
    });
  });
}
