import '../../catalog/domain/artwork.dart';

/// Isolated demo-sponsored content. This is intentionally not part of the
/// Firestore catalog and is never scored or merged into organic sections.
///
/// Replace these values and the asset in `assets/sponsored/` to change the
/// demo sponsor. A real sponsorship system should replace this seam with
/// campaign data from the backend.
abstract final class DemoSponsoredArtwork {
  static const assetPath = 'assets/sponsored/the_wound.png';
  static const label = 'Sponsored';
  static const artistName = 'Tuana Atalay';
  static const title = 'The Wound';

  static const artwork = Artwork(
    artworkId: 'demo_sponsored_the_wound',
    title: title,
    artist: artistName,
    artistId: 'artist_tuana_atalay',
    imageUrl: null,
    sourceType: 'demo_sponsored',
    description: 'Demo sponsored artwork. Not an organic recommendation.',
    creationDate: null,
    artMovement: null,
    artworkType: 'digital_art',
    colors: [],
    themes: [],
    historicalPeriod: null,
    sourceMuseum: 'Sponsored demo',
    sourceUrl: 'asset:///assets/sponsored/the_wound.png',
    isSponsored: true,
    creditLine: 'Demo sponsored placement',
    license: 'Demo content',
    isPublicDomain: false,
    sourceObjectId: null,
    sourceArtistId: 'artist_tuana_atalay',
    sourceArtistRole: 'Artist',
    metadataSource: 'Demo sponsored configuration',
    schemaVersion: 1,
    createdAt: null,
    updatedAt: null,
  );
}
