import '../metadata/metadata_normalizer.dart';

/// Origin of an album's resolved cover artwork.
enum ArtworkSourceType {
  folderImage('folder_image'),
  embeddedApic('embedded_apic'),
  none('none');

  const ArtworkSourceType(this.id);

  final String id;

  static ArtworkSourceType fromId(String? raw) {
    if (raw == null) {
      return ArtworkSourceType.none;
    }
    final String lower = raw.trim().toLowerCase();
    for (final ArtworkSourceType value in ArtworkSourceType.values) {
      if (value.id == lower) {
        return value;
      }
    }
    return ArtworkSourceType.none;
  }
}

/// Immutable resolved artwork metadata attached to an [Album].
final class AlbumArtwork {
  const AlbumArtwork({
    required this.sourceType,
    this.filePath,
    this.width,
    this.height,
    this.byteSize,
    this.mimeType,
    this.sourceTrackPath,
  });

  factory AlbumArtwork.fromJson(Map<String, Object?> json) {
    return AlbumArtwork(
      sourceType: ArtworkSourceType.fromId(json['sourceType'] as String?),
      filePath: json['filePath'] as String?,
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      byteSize: (json['byteSize'] as num?)?.toInt(),
      mimeType: json['mimeType'] as String?,
      sourceTrackPath: json['sourceTrackPath'] as String?,
    );
  }

  final ArtworkSourceType sourceType;
  final String? filePath;
  final int? width;
  final int? height;
  final int? byteSize;
  final String? mimeType;
  final String? sourceTrackPath;

  bool get hasFile => filePath != null && filePath!.trim().isNotEmpty;

  int? get pixelArea {
    final int? w = width;
    final int? h = height;
    if (w == null || h == null || w <= 0 || h <= 0) {
      return null;
    }
    return w * h;
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'sourceType': sourceType.id,
      if (filePath != null) 'filePath': filePath,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (byteSize != null) 'byteSize': byteSize,
      if (mimeType != null) 'mimeType': mimeType,
      if (sourceTrackPath != null) 'sourceTrackPath': sourceTrackPath,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AlbumArtwork &&
        other.sourceType == sourceType &&
        other.filePath == filePath &&
        other.width == width &&
        other.height == height &&
        other.byteSize == byteSize &&
        other.mimeType == mimeType &&
        other.sourceTrackPath == sourceTrackPath;
  }

  @override
  int get hashCode => Object.hash(
    sourceType,
    filePath,
    width,
    height,
    byteSize,
    mimeType,
    sourceTrackPath,
  );
}

/// Candidate cover image considered by [ArtworkResolver].
final class ArtworkCandidate {
  const ArtworkCandidate({
    required this.sourceType,
    required this.byteSize,
    this.filePath,
    this.sourceTrackPath,
    this.fileName,
    this.width,
    this.height,
    this.mimeType,
    this.pictureType,
  });

  final ArtworkSourceType sourceType;
  final int byteSize;
  final String? filePath;
  final String? sourceTrackPath;
  final String? fileName;
  final int? width;
  final int? height;
  final String? mimeType;

  /// ID3v2/FLAC picture type (`3` = Cover (front), `4` = Cover (back), `0` = Other).
  final int? pictureType;

  bool get isValid {
    if (sourceType == ArtworkSourceType.none || byteSize <= 0) {
      return false;
    }
    if (width != null && width! <= 0) {
      return false;
    }
    if (height != null && height! <= 0) {
      return false;
    }
    return true;
  }

  int? get pixelArea {
    final int? w = width;
    final int? h = height;
    if (w == null || h == null || w <= 0 || h <= 0) {
      return null;
    }
    return w * h;
  }

  String get effectiveFileName =>
      fileName ?? (filePath != null ? extractFileName(filePath!) : '');

  AlbumArtwork toAlbumArtwork({String? resolvedPathOverride}) {
    return AlbumArtwork(
      sourceType: sourceType,
      filePath: resolvedPathOverride ?? filePath,
      width: width,
      height: height,
      byteSize: byteSize,
      mimeType: mimeType,
      sourceTrackPath: sourceTrackPath,
    );
  }
}

/// Pure resolver choosing the highest-quality valid album cover across folder
/// images and embedded `APIC` / `PICTURE` frames (SPEC.md Rule 4).
abstract final class ArtworkResolver {
  static final RegExp _secondaryScanPattern = RegExp(
    r'(?:^|[\s._-])(?:back|rear|disc\d*|cd\d*|tray|inlay|inside|booklet|spine|obi)(?:$|[\s._-])',
    caseSensitive: false,
  );

  static final RegExp _preferredFrontPattern = RegExp(
    r'(?:^|[\s._-])(?:cover|folder|front|album|albumart|artwork|jacket|poster)(?:$|[\s._-])|cover',
    caseSensitive: false,
  );

  static final RegExp _thumbnailNamePattern = RegExp(
    r'(?:small|thumb|thumbnail)',
    caseSensitive: false,
  );

  /// Selects the single best cover candidate, or `null` if none are valid.
  static ArtworkCandidate? selectBest(List<ArtworkCandidate> candidates) {
    final List<ArtworkCandidate> valid = candidates
        .where((ArtworkCandidate c) => c.isValid)
        .toList();
    if (valid.isEmpty) {
      return null;
    }

    final List<ArtworkCandidate> folderCandidates = valid
        .where((ArtworkCandidate c) => c.sourceType == ArtworkSourceType.folderImage)
        .toList();
    final List<ArtworkCandidate> embeddedCandidates = valid
        .where((ArtworkCandidate c) => c.sourceType == ArtworkSourceType.embeddedApic)
        .toList();

    final ArtworkCandidate? bestFolder = _pickBestFolder(folderCandidates);
    final ArtworkCandidate? bestEmbedded = _pickBestEmbedded(embeddedCandidates);

    if (bestFolder == null) {
      return bestEmbedded;
    }
    if (bestEmbedded == null) {
      return bestFolder;
    }

    final int folderTier = _folderNameTier(bestFolder.effectiveFileName);
    final int embeddedTier = _embeddedPictureTier(bestEmbedded.pictureType);

    // Do not let an explicit back/inlay scan override a real embedded Front Cover.
    if (folderTier == 1 && embeddedTier >= 2) {
      return bestEmbedded;
    }

    return _compareQuality(bestFolder, bestEmbedded) >= 0
        ? bestFolder
        : bestEmbedded;
  }

  static ArtworkCandidate? _pickBestFolder(List<ArtworkCandidate> candidates) {
    if (candidates.isEmpty) {
      return null;
    }
    final List<ArtworkCandidate> sorted = List<ArtworkCandidate>.of(candidates)
      ..sort((ArtworkCandidate a, ArtworkCandidate b) {
        final int tierCompare = _folderNameTier(
          b.effectiveFileName,
        ).compareTo(_folderNameTier(a.effectiveFileName));
        if (tierCompare != 0) {
          return tierCompare;
        }
        final int qualityCompare = _compareQuality(b, a);
        if (qualityCompare != 0) {
          return qualityCompare;
        }
        return a.effectiveFileName.toLowerCase().compareTo(
          b.effectiveFileName.toLowerCase(),
        );
      });
    return sorted.first;
  }

  static ArtworkCandidate? _pickBestEmbedded(
    List<ArtworkCandidate> candidates,
  ) {
    if (candidates.isEmpty) {
      return null;
    }
    final List<ArtworkCandidate> sorted = List<ArtworkCandidate>.of(candidates)
      ..sort((ArtworkCandidate a, ArtworkCandidate b) {
        final int tierCompare = _embeddedPictureTier(
          b.pictureType,
        ).compareTo(_embeddedPictureTier(a.pictureType));
        if (tierCompare != 0) {
          return tierCompare;
        }
        final int qualityCompare = _compareQuality(b, a);
        if (qualityCompare != 0) {
          return qualityCompare;
        }
        return (a.sourceTrackPath ?? '').compareTo(b.sourceTrackPath ?? '');
      });
    return sorted.first;
  }

  /// Folder image priority tier:
  /// - `3`: explicit front/cover/folder image (not marked as small/thumb)
  /// - `2`: neutral single/custom filename (e.g. `artwork_scan.png`)
  /// - `1`: explicit secondary scan (`back`, `disc`, `booklet`, `inlay`, etc.)
  static int _folderNameTier(String fileName) {
    final String stem = extractFileStem(fileName).trim();
    if (stem.isEmpty) {
      return 2;
    }
    if (_secondaryScanPattern.hasMatch(stem)) {
      return 1;
    }
    if (_preferredFrontPattern.hasMatch(stem) &&
        !_thumbnailNamePattern.hasMatch(stem)) {
      return 3;
    }
    return 2;
  }

  /// Embedded picture priority tier:
  /// - `3`: Front Cover (`pictureType == 3`)
  /// - `2`: Unspecified / Other (`null` or `0`)
  /// - `1`: Secondary types (back cover, leaflet, etc.)
  static int _embeddedPictureTier(int? pictureType) {
    if (pictureType == 3) {
      return 3;
    }
    if (pictureType == null || pictureType == 0) {
      return 2;
    }
    return 1;
  }

  /// Returns `> 0` when [a] is higher quality than [b], `< 0` when [b] is better,
  /// and `0` on exact quality tie (breaking ties in favor of `folderImage`).
  static int _compareQuality(ArtworkCandidate a, ArtworkCandidate b) {
    final int? areaA = a.pixelArea;
    final int? areaB = b.pixelArea;

    if (areaA != null && areaB != null && areaA != areaB) {
      return areaA.compareTo(areaB);
    }

    if (a.byteSize != b.byteSize) {
      return a.byteSize.compareTo(b.byteSize);
    }

    if (a.sourceType != b.sourceType) {
      return a.sourceType == ArtworkSourceType.folderImage ? 1 : -1;
    }

    return 0;
  }
}
