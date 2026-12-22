import 'package:deadwax/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AlbumGrouper (SPEC Rules 1, 2, 3, 4, 6, 7, 8)', () {
    test('recalculates totalDiscs = max(discNumbers) for inconsistent TPOS (1/1 + 2/2) and sorts deterministically', () {
      final List<ScannedTrackInput> inputs = <ScannedTrackInput>[
        // Intentionally out-of-order across both discs.
        ScannedTrackInput(
          albumFolderPath: '/music/unreleased, MISC/unreleased, MISC',
          track: AudioTrack.fromFilePath(
            '/music/unreleased, MISC/unreleased, MISC/2-02 Best Seller.mp3',
            title: 'Best Seller',
            artist: 'Frank Ocean',
            albumArtist: 'Frank Ocean',
            album: 'Unreleased, MISC',
            discNumber: 2,
            totalDiscs: 2,
            trackNumber: 2,
            year: 2013,
            genre: 'R&B/Soul',
          ),
          embeddedArtwork: const ArtworkCandidate(
            sourceType: ArtworkSourceType.embeddedApic,
            sourceTrackPath:
                '/music/unreleased, MISC/unreleased, MISC/2-02 Best Seller.mp3',
            width: 1000,
            height: 1000,
            byteSize: 337465,
            mimeType: 'image/jpeg',
            pictureType: 3,
          ),
        ),
        ScannedTrackInput(
          albumFolderPath: '/music/unreleased, MISC/unreleased, MISC',
          track: AudioTrack.fromFilePath(
            '/music/unreleased, MISC/unreleased, MISC/1-08 4 Tears.mp3',
            title: '4 Tears',
            artist: 'Frank Ocean',
            albumArtist: 'Frank Ocean',
            album: 'Unreleased, MISC',
            discNumber: 1,
            totalDiscs: 1, // Inconsistent real-world TPOS!
            trackNumber: 8,
            year: 2013,
            genre: 'R&B/Soul',
          ),
        ),
        ScannedTrackInput(
          albumFolderPath: '/music/unreleased, MISC/unreleased, MISC',
          track: AudioTrack.fromFilePath(
            '/music/unreleased, MISC/unreleased, MISC/2-01 Theme Music.mp3',
            title: 'Theme Music',
            artist: 'Frank Ocean',
            albumArtist: 'Frank Ocean',
            album: 'Unreleased, MISC',
            discNumber: 2,
            totalDiscs: 2,
            trackNumber: 1,
            year: 2013,
            genre: 'R&B/Soul',
          ),
        ),
        ScannedTrackInput(
          albumFolderPath: '/music/unreleased, MISC/unreleased, MISC',
          track: AudioTrack.fromFilePath(
            '/music/unreleased, MISC/unreleased, MISC/1-01 Rocket Love.mp3',
            title: 'Rocket Love',
            artist: 'Frank Ocean',
            albumArtist: 'Frank Ocean',
            album: 'Unreleased, MISC',
            discNumber: 1,
            totalDiscs: 1, // Inconsistent real-world TPOS!
            trackNumber: 1,
            year: 2013,
            genre: 'R&B/Soul',
          ),
        ),
      ];

      final List<Album> albums = AlbumGrouper.group(
        tracks: inputs,
        resolveEmbeddedArtworkPath: (_, String albumId) =>
            '/cache/artwork/$albumId.jpg',
      );

      expect(albums.length, equals(1));
      final Album album = albums.single;
      expect(album.title, equals('Unreleased, MISC'));
      expect(album.artist, equals('Frank Ocean'));
      expect(album.year, equals(2013));
      expect(album.genre, equals('R&B/Soul'));
      expect(album.totalDiscs, equals(2));
      expect(album.isMultiDisc, isTrue);
      expect(album.discs.length, equals(2));
      expect(album.resolvedSkinId, equals(AlbumSkinId.unreleasedMisc));
      expect(album.catalogNumber, equals('DW-001'));

      expect(
        album.discs[0].tracks.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Rocket Love', '4 Tears']),
      );
      expect(
        album.discs[1].tracks.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Theme Music', 'Best Seller']),
      );
      for (final AudioTrack track in album.tracks) {
        expect(track.totalDiscs, equals(2));
        expect(track.artworkPath, equals('/cache/artwork/${album.id}.jpg'));
      }
      expect(album.artwork?.sourceType, equals(ArtworkSourceType.embeddedApic));
    });

    test('attaches HD folder cover and liner notes while ignoring non-audio entries', () {
      const String folder = '/music/nostalgia, ULTRA/nostalgia, ULTRA';
      final List<ScannedTrackInput> inputs = <ScannedTrackInput>[
        ScannedTrackInput(
          albumFolderPath: folder,
          track: AudioTrack.fromFilePath(
            '$folder/tagmp3_02-strawberry-swing.mp3',
            title: 'Strawberry Swing',
            artist: 'Frank Ocean',
            album: 'nostalgia, ULTRA',
            trackNumber: 2,
          ),
          embeddedArtwork: const ArtworkCandidate(
            sourceType: ArtworkSourceType.embeddedApic,
            sourceTrackPath: '$folder/tagmp3_02-strawberry-swing.mp3',
            width: 500,
            height: 500,
            byteSize: 52297,
            mimeType: 'image/jpeg',
            pictureType: 3,
          ),
        ),
        ScannedTrackInput(
          albumFolderPath: folder,
          track: AudioTrack.fromFilePath(
            '$folder/tagmp3_01-street-fighter.mp3',
            title: 'Street Fighter',
            artist: 'Frank Ocean',
            album: 'nostalgia, ULTRA',
            trackNumber: 1,
          ),
        ),
        // Non-audio entry must be ignored silently.
        ScannedTrackInput(
          albumFolderPath: folder,
          track: AudioTrack.fromFilePath('/music/nostalgia, ULTRA.zip'),
        ),
      ];

      final List<Album> albums = AlbumGrouper.group(
        tracks: inputs,
        folderExtrasByPath: <String, ScannedFolderExtras>{
          folder: ScannedFolderExtras(
            folderPath: folder,
            folderArtworks: const <ArtworkCandidate>[
              ArtworkCandidate(
                sourceType: ArtworkSourceType.folderImage,
                filePath: '$folder/nostalcover.png',
                width: 1417,
                height: 1417,
                byteSize: 2921694,
                mimeType: 'image/png',
              ),
            ],
            linerNotes: const <LinerNote>[
              LinerNote(
                id: '$folder/the thank yous (Autosaved) (1).rtf',
                filePath: '$folder/the thank yous (Autosaved) (1).rtf',
                title: 'the thank yous',
                format: LinerNoteFormat.rtf,
                plainText: 'thank you note text',
              ),
            ],
          ),
        },
      );

      expect(albums.length, equals(1));
      final Album album = albums.single;
      expect(album.year, isNull);
      expect(album.genre, isNull);
      expect(album.resolvedSkinId, equals(AlbumSkinId.nostalgiaUltra));
      expect(album.artwork?.sourceType, equals(ArtworkSourceType.folderImage));
      expect(album.artwork?.filePath, equals('$folder/nostalcover.png'));
      expect(album.linerNotes.length, equals(1));
      expect(album.linerNotes.first.title, equals('the thank yous'));
      expect(
        album.tracks.map((AudioTrack t) => t.title).toList(),
        equals(<String>['Street Fighter', 'Strawberry Swing']),
      );
    });

    test('applies manual skin override by album ID', () {
      const String folder = '/music/Archive/Custom Demo';
      final List<ScannedTrackInput> inputs = <ScannedTrackInput>[
        ScannedTrackInput(
          albumFolderPath: folder,
          track: AudioTrack.fromFilePath(
            '$folder/01 Opening.flac',
            title: 'Opening',
            artist: 'Independent Artist',
            album: 'Custom Demo',
          ),
        ),
      ];

      final List<Album> initial = AlbumGrouper.group(tracks: inputs);
      expect(initial.single.resolvedSkinId, equals(AlbumSkinId.deadwaxCore));
      expect(initial.single.isSkinOverridden, isFalse);

      final List<Album> overridden = AlbumGrouper.group(
        tracks: inputs,
        skinOverrides: <String, AlbumSkinId>{
          initial.single.id: AlbumSkinId.endless,
        },
      );
      expect(overridden.single.resolvedSkinId, equals(AlbumSkinId.endless));
      expect(overridden.single.isSkinOverridden, isTrue);
    });
  });
}
