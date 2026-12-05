import 'package:cloud_firestore/cloud_firestore.dart';

import 'catalog_parsing.dart';

class Artwork {
  const Artwork({
    required this.artworkId,
    required this.title,
    required this.artist,
    required this.artistId,
    required this.imageUrl,
    this.sourceImageUrl,
    this.sourceType,
    this.licenseUrl,
    this.attribution,
    this.sourceFileId,
    this.redistributionAllowed,
    this.commercialUseAllowed,
    this.shareAlike,
    this.imageModified,
    required this.description,
    required this.creationDate,
    required this.artMovement,
    required this.artworkType,
    required this.colors,
    required this.themes,
    required this.historicalPeriod,
    required this.sourceMuseum,
    required this.sourceUrl,
    required this.isSponsored,
    required this.creditLine,
    required this.license,
    required this.isPublicDomain,
    required this.sourceObjectId,
    required this.sourceArtistId,
    required this.sourceArtistRole,
    required this.metadataSource,
    required this.schemaVersion,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Artwork.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw const FormatException('Artwork document has no data');
    }
    return Artwork.fromMap(data, documentId: document.id);
  }

  factory Artwork.fromMap(
    Map<String, Object?> data, {
    String? documentId,
  }) {
    final artworkId = documentId ?? readRequiredString(data, 'artworkId');
    return Artwork(
      artworkId: artworkId,
      title: readRequiredString(data, 'title'),
      artist: readRequiredString(data, 'artist'),
      artistId: readRequiredString(data, 'artistId'),
      imageUrl: readOptionalString(data, 'imageUrl'),
      sourceImageUrl: readOptionalString(data, 'sourceImageUrl'),
      sourceType: readOptionalString(data, 'sourceType'),
      licenseUrl: readOptionalString(data, 'licenseUrl'),
      attribution: readOptionalString(data, 'attribution'),
      sourceFileId: readOptionalString(data, 'sourceFileId'),
      redistributionAllowed: readOptionalBool(data, 'redistributionAllowed'),
      commercialUseAllowed: readOptionalBool(data, 'commercialUseAllowed'),
      shareAlike: readOptionalBool(data, 'shareAlike'),
      imageModified: readOptionalBool(data, 'imageModified'),
      description: readOptionalString(data, 'description'),
      creationDate: readOptionalString(data, 'creationDate'),
      artMovement: readOptionalString(data, 'artMovement'),
      artworkType: readRequiredString(data, 'artworkType'),
      colors: readStringList(data, 'colors'),
      themes: readStringList(data, 'themes'),
      historicalPeriod: readOptionalString(data, 'historicalPeriod'),
      sourceMuseum: readRequiredString(data, 'sourceMuseum'),
      sourceUrl: readRequiredString(data, 'sourceUrl'),
      isSponsored: readRequiredBool(data, 'isSponsored'),
      creditLine: readOptionalString(data, 'creditLine'),
      license: readRequiredString(data, 'license'),
      isPublicDomain: readRequiredBool(data, 'isPublicDomain'),
      sourceObjectId: readOptionalString(data, 'sourceObjectId'),
      sourceArtistId: readOptionalString(data, 'sourceArtistId'),
      sourceArtistRole: readOptionalString(data, 'sourceArtistRole'),
      metadataSource: readRequiredString(data, 'metadataSource'),
      schemaVersion: readRequiredInt(data, 'schemaVersion'),
      createdAt: readTimestamp(data['createdAt']),
      updatedAt: readTimestamp(data['updatedAt']),
    );
  }

  final String artworkId;
  final String title;
  final String artist;
  final String artistId;
  final String? imageUrl;

  /// Original source image URL retained when [imageUrl] points at a delivery
  /// copy such as Cloudflare R2.
  final String? sourceImageUrl;

  /// `met_museum` or `wikimedia_commons`; null for legacy Met records.
  final String? sourceType;
  final String? licenseUrl;
  final String? attribution;
  final String? sourceFileId;
  final bool? redistributionAllowed;
  final bool? commercialUseAllowed;
  final bool? shareAlike;
  final bool? imageModified;
  final String? description;
  final String? creationDate;
  final String? artMovement;
  final String artworkType;
  final List<String> colors;
  final List<String> themes;
  final String? historicalPeriod;
  final String sourceMuseum;
  final String sourceUrl;
  final bool isSponsored;
  final String? creditLine;
  final String license;
  final bool isPublicDomain;
  final String? sourceObjectId;
  final String? sourceArtistId;
  final String? sourceArtistRole;
  final String metadataSource;
  final int schemaVersion;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Map<String, Object?> toMap() {
    return {
      'artworkId': artworkId,
      'title': title,
      'artist': artist,
      'artistId': artistId,
      'imageUrl': imageUrl,
      'sourceImageUrl': sourceImageUrl,
      'sourceType': sourceType,
      'licenseUrl': licenseUrl,
      'attribution': attribution,
      'sourceFileId': sourceFileId,
      'redistributionAllowed': redistributionAllowed,
      'commercialUseAllowed': commercialUseAllowed,
      'shareAlike': shareAlike,
      'imageModified': imageModified,
      'description': description,
      'creationDate': creationDate,
      'artMovement': artMovement,
      'artworkType': artworkType,
      'colors': List<String>.from(colors),
      'themes': List<String>.from(themes),
      'historicalPeriod': historicalPeriod,
      'sourceMuseum': sourceMuseum,
      'sourceUrl': sourceUrl,
      'isSponsored': isSponsored,
      'creditLine': creditLine,
      'license': license,
      'isPublicDomain': isPublicDomain,
      'sourceObjectId': sourceObjectId,
      'sourceArtistId': sourceArtistId,
      'sourceArtistRole': sourceArtistRole,
      'metadataSource': metadataSource,
      'schemaVersion': schemaVersion,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
}
