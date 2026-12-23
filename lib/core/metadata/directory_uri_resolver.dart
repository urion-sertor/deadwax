/// Pure Dart converter resolving platform directory picker URIs (`file://` and
/// Android Storage Access Framework `content://` tree URIs) into real local
/// filesystem paths usable by `LibraryScannerService` and `libmpv`.
String? resolvePickedDirectoryPath(String? rawUriOrPath) {
  if (rawUriOrPath == null) {
    return null;
  }
  final String trimmed = rawUriOrPath.trim();
  if (trimmed.isEmpty) {
    return null;
  }

  // Plain Windows drive path (e.g. `F:\Music` or `C:/Music`).
  if (RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(trimmed)) {
    return trimmed;
  }

  // Plain POSIX path (e.g. `/storage/emulated/0/Music`).
  if (trimmed.startsWith('/')) {
    return trimmed;
  }

  // Windows UNC network path (e.g. `\\NAS\Music`).
  if (trimmed.startsWith(r'\\')) {
    return trimmed;
  }

  final Uri? uri = Uri.tryParse(trimmed);
  if (uri == null) {
    return null;
  }

  if (uri.scheme == 'file') {
    return _resolveFileUri(uri);
  }

  if (uri.scheme == 'content') {
    return _resolveAndroidContentTreeUri(uri);
  }

  return null;
}

String? _resolveFileUri(Uri uri) {
  final String decodedPath = Uri.decodeComponent(uri.path);
  if (decodedPath.isEmpty) {
    return null;
  }

  // UNC file URI: `file://server/share/Music`
  if (uri.host.isNotEmpty) {
    final String winRest = decodedPath.replaceAll('/', r'\');
    return '\\\\${uri.host}$winRest';
  }

  // Windows drive file URI: `file:///F:/Music/Albums` -> `/F:/Music/Albums`
  if (RegExp(r'^/[a-zA-Z]:/').hasMatch(decodedPath)) {
    return decodedPath.substring(1).replaceAll('/', r'\');
  }
  if (RegExp(r'^/[a-zA-Z]:$').hasMatch(decodedPath)) {
    return '${decodedPath.substring(1)}\\';
  }

  return decodedPath;
}

String? _resolveAndroidContentTreeUri(Uri uri) {
  final List<String> segments = uri.pathSegments;
  if (segments.isEmpty) {
    return null;
  }

  // Extract document/tree identifier after `tree` or `document` segment.
  String? docId;
  final int docIndex = segments.lastIndexOf('document');
  final int treeIndex = segments.lastIndexOf('tree');
  if (docIndex >= 0 && docIndex + 1 < segments.length) {
    docId = segments[docIndex + 1];
  } else if (treeIndex >= 0 && treeIndex + 1 < segments.length) {
    docId = segments[treeIndex + 1];
  }

  if (docId == null || docId.trim().isEmpty) {
    return null;
  }

  final String decodedId = Uri.decodeComponent(docId).trim();
  if (decodedId.isEmpty) {
    return null;
  }

  // Raw path inside provider (e.g. `raw:/storage/emulated/0/Download/Music`).
  if (decodedId.startsWith('raw:')) {
    final String rawPath = decodedId.substring(4).trim();
    return rawPath.startsWith('/') ? rawPath : null;
  }
  if (decodedId.startsWith('/storage/')) {
    return decodedId;
  }

  // Downloads root shortcut.
  final String authority = uri.authority.toLowerCase();
  if (authority == 'com.android.providers.downloads.documents') {
    if (decodedId == 'downloads') {
      return '/storage/emulated/0/Download';
    }
  }

  // Standard ExternalStorageProvider format: `<volume>:<relativePath>`
  final int colonIndex = decodedId.indexOf(':');
  if (colonIndex <= 0) {
    return null;
  }

  final String volume = decodedId.substring(0, colonIndex).trim();
  final String relative = decodedId
      .substring(colonIndex + 1)
      .trim()
      .replaceAll(r'\', '/')
      .replaceFirst(RegExp('^/+'), '');

  final String baseDir;
  if (volume.toLowerCase() == 'primary') {
    baseDir = '/storage/emulated/0';
  } else if (volume.toLowerCase() == 'home') {
    baseDir = '/storage/emulated/0/Documents';
  } else if (RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(volume)) {
    baseDir = '/storage/$volume';
  } else {
    return null;
  }

  if (relative.isEmpty) {
    return baseDir;
  }
  return '$baseDir/$relative';
}
