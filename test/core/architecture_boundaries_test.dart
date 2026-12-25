import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Architecture boundaries (AGENTS.md & SPEC.md)', () {
    test('lib/core/ contains pure Dart only with zero forbidden imports', () {
      final Directory coreDir = Directory('lib/core');
      expect(coreDir.existsSync(), isTrue, reason: 'lib/core must exist.');

      final List<File> dartFiles = coreDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((File file) => file.path.endsWith('.dart'))
          .toList();

      expect(dartFiles, isNotEmpty, reason: 'lib/core must contain Dart files.');

      const List<String> forbiddenPatterns = <String>[
        'package:flutter/',
        'package:material_ui/',
        'package:media_kit/',
        'package:audio_service/',
        'package:audio_session/',
        'package:file_picker/',
        'package:ffi/',
        'dart:io',
        'dart:ffi',
        'dart:ui',
        '/services/',
        '/ui/',
      ];

      final List<String> violations = <String>[];
      for (final File file in dartFiles) {
        final List<String> lines = file.readAsLinesSync();
        for (int index = 0; index < lines.length; index++) {
          final String trimmed = lines[index].trim();
          if (!trimmed.startsWith('import ') && !trimmed.startsWith('export ')) {
            continue;
          }
          for (final String forbidden in forbiddenPatterns) {
            if (trimmed.contains(forbidden)) {
              violations.add('${file.path}:${index + 1}: $trimmed');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Forbidden imports found in lib/core:\n${violations.join('\n')}',
      );
    });
  });

  group('Copyright & secrets hygiene', () {
    test('.gitignore blocks all copyrighted media, libraries, and local secrets', () {
      final File gitignore = File('.gitignore');
      expect(gitignore.existsSync(), isTrue);

      final String content = gitignore.readAsStringSync();
      const List<String> requiredEntries = <String>[
        'music-example/',
        '*.mp3',
        '*.flac',
        '*.wav',
        '*.m4a',
        '*.aac',
        '*.ogg',
        '*.opus',
        '*.lrc',
        '*.cue',
        '*.rtf',
        '*.zip',
        '.env',
        'discord_covers.json',
        '*.jks',
        '**/android/key.properties',
      ];

      for (final String entry in requiredEntries) {
        expect(
          content,
          contains(entry),
          reason: '.gitignore must block "$entry".',
        );
      }

      // Ensure local folder ignores do not shadow source directories under lib/.
      final List<String> lines = content
          .split(RegExp(r'\r?\n'))
          .map((String l) => l.trim())
          .toList();
      expect(lines, isNot(contains('audio/')));
      expect(lines, isNot(contains('library/')));
      expect(lines, isNot(contains('covers/')));
    });

    test('.env.example documents DISCORD_APP_ID without embedding a secret value', () {
      final File envExample = File('.env.example');
      expect(envExample.existsSync(), isTrue);

      final String content = envExample.readAsStringSync();
      expect(content, contains('DISCORD_APP_ID='));
      expect(
        RegExp(r'^DISCORD_APP_ID=\d+', multiLine: true).hasMatch(content),
        isFalse,
        reason: '.env.example must never embed a real Discord App ID.',
      );
    });
  });
}
