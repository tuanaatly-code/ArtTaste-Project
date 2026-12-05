import 'package:cloud_firestore/cloud_firestore.dart';

import 'catalog_parsing.dart';

class Artist {
  const Artist({
    required this.artistId,
    required this.name,
    required this.biography,
    required this.imageUrl,
    required this.website,
    required this.artistType,
    this.sourceArtistId,
    required this.schemaVersion,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Artist.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw const FormatException('Artist document has no data');
    }
    return Artist.fromMap(data, documentId: document.id);
  }

  factory Artist.fromMap(
    Map<String, Object?> data, {
    String? documentId,
  }) {
    final artistId = documentId ?? readRequiredString(data, 'artistId');
    return Artist(
      artistId: artistId,
      name: readRequiredString(data, 'name'),
      biography: readOptionalString(data, 'biography'),
      imageUrl: readOptionalString(data, 'imageUrl'),
      website: readOptionalString(data, 'website'),
      artistType: readRequiredString(data, 'artistType'),
      sourceArtistId: readOptionalString(data, 'sourceArtistId'),
      schemaVersion: readRequiredInt(data, 'schemaVersion'),
      createdAt: readTimestamp(data['createdAt']),
      updatedAt: readTimestamp(data['updatedAt']),
    );
  }

  final String artistId;
  final String name;
  final String? biography;
  final String? imageUrl;
  final String? website;
  final String artistType;
  final String? sourceArtistId;
  final int schemaVersion;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Map<String, Object?> toMap() {
    return {
      'artistId': artistId,
      'name': name,
      'biography': biography,
      'imageUrl': imageUrl,
      'website': website,
      'artistType': artistType,
      'sourceArtistId': sourceArtistId,
      'schemaVersion': schemaVersion,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
}
