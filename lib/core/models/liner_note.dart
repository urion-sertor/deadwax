/// Supported local liner note document formats.
enum LinerNoteFormat {
  rtf('rtf'),
  txt('txt'),
  md('md');

  const LinerNoteFormat(this.extension);

  final String extension;

  static LinerNoteFormat? fromExtension(String? ext) {
    if (ext == null) {
      return null;
    }
    final String lower = ext.trim().toLowerCase();
    for (final LinerNoteFormat format in LinerNoteFormat.values) {
      if (format.extension == lower) {
        return format;
      }
    }
    return null;
  }
}

/// Immutable representation of an album's local liner note (e.g. `.rtf`, `.txt`, `.md`).
final class LinerNote {
  const LinerNote({
    required this.id,
    required this.filePath,
    required this.title,
    required this.format,
    required this.plainText,
    this.modifiedAtMs,
  });

  factory LinerNote.fromJson(Map<String, Object?> json) {
    final String filePath = (json['filePath'] as String?) ?? '';
    return LinerNote(
      id: (json['id'] as String?) ?? filePath,
      filePath: filePath,
      title: (json['title'] as String?) ?? 'Liner Notes',
      format:
          LinerNoteFormat.fromExtension(json['format'] as String?) ??
          LinerNoteFormat.txt,
      plainText: (json['plainText'] as String?) ?? '',
      modifiedAtMs: (json['modifiedAtMs'] as num?)?.toInt(),
    );
  }

  final String id;
  final String filePath;
  final String title;
  final LinerNoteFormat format;
  final String plainText;
  final int? modifiedAtMs;

  bool get isEmpty => plainText.trim().isEmpty;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'filePath': filePath,
      'title': title,
      'format': format.extension,
      'plainText': plainText,
      if (modifiedAtMs != null) 'modifiedAtMs': modifiedAtMs,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is LinerNote &&
        other.id == id &&
        other.filePath == filePath &&
        other.title == title &&
        other.format == format &&
        other.plainText == plainText &&
        other.modifiedAtMs == modifiedAtMs;
  }

  @override
  int get hashCode =>
      Object.hash(id, filePath, title, format, plainText, modifiedAtMs);
}
