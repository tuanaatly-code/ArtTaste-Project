import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/async/first_event_timeout.dart';
import '../../auth/application/auth_providers.dart';
import '../data/artist_repository.dart';
import '../data/artwork_repository.dart';
import '../domain/artist.dart';
import '../domain/artwork.dart';

const catalogLoadTimeout = Duration(seconds: 15);

final catalogLoadTimeoutProvider = Provider<Duration>(
  (ref) => catalogLoadTimeout,
);

final artworkRepositoryProvider = Provider<ArtworkRepository>(
  (ref) => FirestoreArtworkRepository(),
);

final artistRepositoryProvider = Provider<ArtistRepository>(
  (ref) => FirestoreArtistRepository(),
);

final artworkCatalogProvider = StreamProvider<List<Artwork>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(const <Artwork>[]);
  }
  return timeoutFirstEvent(
    ref.watch(artworkRepositoryProvider).watchArtworks(),
    ref.watch(catalogLoadTimeoutProvider),
  );
}, retry: (retryCount, error) => null);

final artistCatalogProvider = StreamProvider<List<Artist>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(const <Artist>[]);
  }
  return timeoutFirstEvent(
    ref.watch(artistRepositoryProvider).watchArtists(),
    ref.watch(catalogLoadTimeoutProvider),
  );
}, retry: (retryCount, error) => null);

final artworkByIdProvider = StreamProvider.family<Artwork?, String>((
  ref,
  artworkId,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(null);
  }
  return timeoutFirstEvent(
    ref.watch(artworkRepositoryProvider).watchArtwork(artworkId),
    ref.watch(catalogLoadTimeoutProvider),
  );
}, retry: (retryCount, error) => null);

final artistByIdProvider = StreamProvider.family<Artist?, String>((
  ref,
  artistId,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(null);
  }
  return timeoutFirstEvent(
    ref.watch(artistRepositoryProvider).watchArtist(artistId),
    ref.watch(catalogLoadTimeoutProvider),
  );
}, retry: (retryCount, error) => null);
