import 'dart:io';

import 'package:path/path.dart' as p;

/// Parses simple `KEY=VALUE` lines from a local `.env` file.
Map<String, String> parseDotEnvContent(String content) {
  final Map<String, String> values = <String, String>{};
  for (final String rawLine in content.split(RegExp(r'\r?\n'))) {
    final String line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) {
      continue;
    }
    final int eqIndex = line.indexOf('=');
    if (eqIndex <= 0) {
      continue;
    }
    final String key = line.substring(0, eqIndex).trim();
    String value = line.substring(eqIndex + 1).trim();
    if (value.length >= 2) {
      final bool doubleQuoted = value.startsWith('"') && value.endsWith('"');
      final bool singleQuoted = value.startsWith("'") && value.endsWith("'");
      if (doubleQuoted || singleQuoted) {
        value = value.substring(1, value.length - 1);
      }
    }
    if (key.isNotEmpty) {
      values[key] = value;
    }
  }
  return values;
}

/// Resolves `DISCORD_APP_ID` from compile-time define, process env, or local `.env`.
///
/// Never throws if `.env` does not exist or cannot be read.
Future<String?> loadLocalDiscordAppId({
  String? dartDefineValue,
  Map<String, String>? environment,
  List<String>? candidateEnvFiles,
}) async {
  final String? fromDefine = _cleanNonEmpty(
    dartDefineValue ?? const String.fromEnvironment('DISCORD_APP_ID'),
  );
  if (fromDefine != null) {
    return fromDefine;
  }

  final Map<String, String> env = environment ?? Platform.environment;
  final String? fromEnv = _cleanNonEmpty(env['DISCORD_APP_ID']);
  if (fromEnv != null) {
    return fromEnv;
  }

  final List<String> candidates = candidateEnvFiles ?? _defaultEnvFilePaths();
  for (final String filePath in candidates) {
    try {
      final File file = File(filePath);
      if (!await file.exists()) {
        continue;
      }
      final String content = await file.readAsString();
      final Map<String, String> parsed = parseDotEnvContent(content);
      final String? value = _cleanNonEmpty(parsed['DISCORD_APP_ID']);
      if (value != null) {
        return value;
      }
    } catch (_) {
      // Ignore unreadable local env files; Discord RPC remains optional.
    }
  }

  return null;
}

List<String> _defaultEnvFilePaths() {
  final List<String> paths = <String>[
    p.join(Directory.current.path, '.env'),
  ];
  try {
    final String exeDir = p.dirname(Platform.resolvedExecutable);
    final String besideExe = p.join(exeDir, '.env');
    if (!paths.contains(besideExe)) {
      paths.add(besideExe);
    }
  } catch (_) {
    // Platform.resolvedExecutable may not resolve on some embedded targets.
  }
  return paths;
}

String? _cleanNonEmpty(String? raw) {
  if (raw == null) {
    return null;
  }
  final String trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}
