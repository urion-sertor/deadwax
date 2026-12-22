import 'dart:io';

import 'package:deadwax/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDotEnvContent', () {
    test('parses quoted and unquoted entries while ignoring comments', () {
      const String sample = '''
# Local Discord configuration
DISCORD_APP_ID="123456789012345678"
EMPTY_KEY=
SINGLE_QUOTED='hello world'
INVALID_LINE_WITHOUT_EQUALS
''';

      final Map<String, String> parsed = parseDotEnvContent(sample);
      expect(parsed['DISCORD_APP_ID'], equals('123456789012345678'));
      expect(parsed['EMPTY_KEY'], equals(''));
      expect(parsed['SINGLE_QUOTED'], equals('hello world'));
      expect(parsed.containsKey('INVALID_LINE_WITHOUT_EQUALS'), isFalse);
    });
  });

  group('loadLocalDiscordAppId', () {
    test('respects priority: dartDefine > process env > .env file', () async {
      final Directory tempDir = await Directory.systemTemp.createTemp(
        'deadwax_env_test_',
      );
      addTearDown(() => tempDir.delete(recursive: true));

      final File envFile = File('${tempDir.path}${Platform.pathSeparator}.env');
      await envFile.writeAsString('DISCORD_APP_ID=from_file\n');

      expect(
        await loadLocalDiscordAppId(
          dartDefineValue: 'from_define',
          environment: const <String, String>{'DISCORD_APP_ID': 'from_env'},
          candidateEnvFiles: <String>[envFile.path],
        ),
        equals('from_define'),
      );

      expect(
        await loadLocalDiscordAppId(
          dartDefineValue: '',
          environment: const <String, String>{'DISCORD_APP_ID': 'from_env'},
          candidateEnvFiles: <String>[envFile.path],
        ),
        equals('from_env'),
      );

      expect(
        await loadLocalDiscordAppId(
          dartDefineValue: '',
          environment: const <String, String>{},
          candidateEnvFiles: <String>[envFile.path],
        ),
        equals('from_file'),
      );
    });

    test('returns null cleanly when no source exists', () async {
      expect(
        await loadLocalDiscordAppId(
          dartDefineValue: '',
          environment: const <String, String>{},
          candidateEnvFiles: const <String>['nonexistent_deadwax_test.env'],
        ),
        isNull,
      );
    });
  });
}
