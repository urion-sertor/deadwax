import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolvePickedDirectoryPath', () {
    test('preserves plain Windows, UNC, and POSIX directory paths', () {
      expect(
        resolvePickedDirectoryPath(r'F:\Music\Frank Ocean'),
        equals(r'F:\Music\Frank Ocean'),
      );
      expect(
        resolvePickedDirectoryPath('/storage/emulated/0/Music'),
        equals('/storage/emulated/0/Music'),
      );
      expect(
        resolvePickedDirectoryPath(r'\\NAS\Archive\Vinyl'),
        equals(r'\\NAS\Archive\Vinyl'),
      );
    });

    test('decodes file:// URIs on Windows and Android/POSIX', () {
      expect(
        resolvePickedDirectoryPath('file:///F:/Music/Frank%20Ocean'),
        equals(r'F:\Music\Frank Ocean'),
      );
      expect(
        resolvePickedDirectoryPath('file:///storage/emulated/0/My%20Music'),
        equals('/storage/emulated/0/My Music'),
      );
    });

    test('resolves Android SAF primary, home, SD volume, and downloads tree URIs', () {
      expect(
        resolvePickedDirectoryPath(
          'content://com.android.externalstorage.documents/tree/primary%3AMusic%2FDeadwax',
        ),
        equals('/storage/emulated/0/Music/Deadwax'),
      );
      expect(
        resolvePickedDirectoryPath(
          'content://com.android.externalstorage.documents/tree/primary%3A',
        ),
        equals('/storage/emulated/0'),
      );
      expect(
        resolvePickedDirectoryPath(
          'content://com.android.externalstorage.documents/tree/home%3AAudio',
        ),
        equals('/storage/emulated/0/Documents/Audio'),
      );
      expect(
        resolvePickedDirectoryPath(
          'content://com.android.externalstorage.documents/tree/4E2A-9F01%3FLAC%2FAlbums'
              .replaceFirst('%3F', '%3AF'),
        ),
        equals('/storage/4E2A-9F01/FLAC/Albums'),
      );
      expect(
        resolvePickedDirectoryPath(
          'content://com.android.providers.downloads.documents/tree/raw%3A%2Fstorage%2Femulated%2F0%2FDownload%2FMixtapes',
        ),
        equals('/storage/emulated/0/Download/Mixtapes'),
      );
      expect(
        resolvePickedDirectoryPath(
          'content://com.android.providers.downloads.documents/tree/downloads',
        ),
        equals('/storage/emulated/0/Download'),
      );
    });

    test('returns null for blank or unresolvable opaque URIs', () {
      expect(resolvePickedDirectoryPath(null), isNull);
      expect(resolvePickedDirectoryPath('   '), isNull);
      expect(
        resolvePickedDirectoryPath('content://com.example.opaque/tree/99182'),
        isNull,
      );
    });
  });
}
