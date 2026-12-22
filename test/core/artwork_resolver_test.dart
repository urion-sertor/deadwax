import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArtworkResolver (SPEC Rule 4)', () {
    test('prefers HD folder image (nostalcover.png 1417x1417 / 2.9 MB) over low-res embedded APIC (52 KB)', () {
      final ArtworkCandidate? winner = ArtworkResolver.selectBest(
        const <ArtworkCandidate>[
          ArtworkCandidate(
            sourceType: ArtworkSourceType.embeddedApic,
            sourceTrackPath: '/music/nostalgia, ULTRA/tagmp3_01-street-fighter.mp3',
            width: 500,
            height: 500,
            byteSize: 52297,
            mimeType: 'image/jpeg',
            pictureType: 3,
          ),
          ArtworkCandidate(
            sourceType: ArtworkSourceType.folderImage,
            filePath: '/music/nostalgia, ULTRA/nostalcover.png',
            width: 1417,
            height: 1417,
            byteSize: 2921694,
            mimeType: 'image/png',
          ),
        ],
      );

      expect(winner, isNotNull);
      expect(winner!.sourceType, equals(ArtworkSourceType.folderImage));
      expect(winner.filePath, equals('/music/nostalgia, ULTRA/nostalcover.png'));
    });

    test('falls back to embedded APIC when folder has no standalone images (Unreleased, MISC)', () {
      final ArtworkCandidate? winner = ArtworkResolver.selectBest(
        const <ArtworkCandidate>[
          ArtworkCandidate(
            sourceType: ArtworkSourceType.embeddedApic,
            sourceTrackPath: '/music/unreleased, MISC/1-01 Rocket Love.mp3',
            width: 1000,
            height: 1000,
            byteSize: 337465,
            mimeType: 'image/jpeg',
            pictureType: 3,
          ),
        ],
      );

      expect(winner, isNotNull);
      expect(winner!.sourceType, equals(ArtworkSourceType.embeddedApic));
      expect(winner.byteSize, equals(337465));
    });

    test('prefers higher-resolution embedded APIC over tiny folder thumbnail', () {
      final ArtworkCandidate? winner = ArtworkResolver.selectBest(
        const <ArtworkCandidate>[
          ArtworkCandidate(
            sourceType: ArtworkSourceType.folderImage,
            filePath: '/music/Album/folder.jpg',
            width: 200,
            height: 200,
            byteSize: 14000,
            mimeType: 'image/jpeg',
          ),
          ArtworkCandidate(
            sourceType: ArtworkSourceType.embeddedApic,
            sourceTrackPath: '/music/Album/01.flac',
            width: 1200,
            height: 1200,
            byteSize: 640000,
            mimeType: 'image/jpeg',
            pictureType: 3,
          ),
        ],
      );

      expect(winner, isNotNull);
      expect(winner!.sourceType, equals(ArtworkSourceType.embeddedApic));
    });

    test('prefers front/cover folder images over back/disc scans even if back scan is larger', () {
      final ArtworkCandidate? winner = ArtworkResolver.selectBest(
        const <ArtworkCandidate>[
          ArtworkCandidate(
            sourceType: ArtworkSourceType.folderImage,
            filePath: '/music/Album/back.png',
            width: 2400,
            height: 2400,
            byteSize: 5000000,
          ),
          ArtworkCandidate(
            sourceType: ArtworkSourceType.folderImage,
            filePath: '/music/Album/cover.jpg',
            width: 1000,
            height: 1000,
            byteSize: 400000,
          ),
        ],
      );

      expect(winner, isNotNull);
      expect(winner!.filePath, equals('/music/Album/cover.jpg'));
    });

    test('ignores zero-byte or invalid dimension candidates', () {
      final ArtworkCandidate? winner = ArtworkResolver.selectBest(
        const <ArtworkCandidate>[
          ArtworkCandidate(
            sourceType: ArtworkSourceType.folderImage,
            filePath: '/music/Album/corrupt.png',
            byteSize: 0,
          ),
          ArtworkCandidate(
            sourceType: ArtworkSourceType.folderImage,
            filePath: '/music/Album/bad_dims.png',
            width: 0,
            height: 500,
            byteSize: 12000,
          ),
        ],
      );

      expect(winner, isNull);
    });
  });
}
