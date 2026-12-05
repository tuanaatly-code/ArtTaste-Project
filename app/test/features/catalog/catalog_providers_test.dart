import 'dart:async';

import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';
import '../../helpers/fake_catalog_repositories.dart';

void main() {
  authenticated() {
    return authStateProvider.overrideWith(
      (ref) => Stream<AppUser?>.value(
        const AppUser(uid: 'ada', email: 'ada@example.com'),
      ),
    );
  }

  test('artwork catalog exposes loading and success states', () async {
    final repository = FakeArtworkRepository()..delay = true;
    final container = ProviderContainer(
      overrides: [
        authenticated(),
        artworkRepositoryProvider.overrideWithValue(repository),
      ],
    );

    final subscription = container.listen(
      artworkCatalogProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await repository.dispose();
    });

    expect(container.read(artworkCatalogProvider).isLoading, isTrue);

    await pumpEventQueue();
    repository.emitCatalog([sampleArtwork(title: 'Loaded work')]);
    await pumpEventQueue();

    final state = container.read(artworkCatalogProvider);
    expect(state.hasValue, isTrue);
    expect(state.value?.single.title, 'Loaded work');
  });

  test('artwork catalog exposes an error state', () async {
    final repository = FakeArtworkRepository()
      ..catalogError = StateError('offline');
    final container = ProviderContainer(
      overrides: [
        authenticated(),
        artworkRepositoryProvider.overrideWithValue(repository),
      ],
    );

    final subscription = container.listen(
      artworkCatalogProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await repository.dispose();
    });
    await pumpEventQueue();

    expect(container.read(artworkCatalogProvider).hasError, isTrue);
  });

  test('artwork catalog times out instead of loading forever', () async {
    final repository = FakeArtworkRepository()..delay = true;
    final container = ProviderContainer(
      overrides: [
        authenticated(),
        artworkRepositoryProvider.overrideWithValue(repository),
        catalogLoadTimeoutProvider.overrideWithValue(
          const Duration(milliseconds: 1),
        ),
      ],
    );

    final subscription = container.listen(
      artworkCatalogProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await repository.dispose();
    });

    await Future<void>.delayed(const Duration(milliseconds: 200));

    final state = container.read(artworkCatalogProvider);
    expect(state.hasError, isTrue);
    expect(state.error, isA<TimeoutException>());
  });

  test('healthy catalog stream may stay idle after its first event', () async {
    final repository = FakeArtworkRepository()
      ..catalog = [sampleArtwork(title: 'Idle but healthy')];
    final container = ProviderContainer(
      overrides: [
        authenticated(),
        artworkRepositoryProvider.overrideWithValue(repository),
        catalogLoadTimeoutProvider.overrideWithValue(
          const Duration(milliseconds: 100),
        ),
      ],
    );

    final subscription = container.listen(
      artworkCatalogProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await repository.dispose();
    });

    await Future<void>.delayed(const Duration(milliseconds: 200));

    final state = container.read(artworkCatalogProvider);
    expect(state.hasError, isFalse);
    expect(state.value?.single.title, 'Idle but healthy');
  });

  test('individual artwork and artist lookups resolve by ID', () async {
    final artworkRepository = FakeArtworkRepository()
      ..artwork = sampleArtwork(artworkId: 'met_1001');
    final artistRepository = FakeArtistRepository()
      ..artist = sampleArtist(artistId: 'artist_ada_example');
    final container = ProviderContainer(
      overrides: [
        authenticated(),
        artworkRepositoryProvider.overrideWithValue(artworkRepository),
        artistRepositoryProvider.overrideWithValue(artistRepository),
      ],
    );

    final artworkSubscription = container.listen(
      artworkByIdProvider('met_1001'),
      (previous, next) {},
      fireImmediately: true,
    );
    final artistSubscription = container.listen(
      artistByIdProvider('artist_ada_example'),
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      artworkSubscription.close();
      artistSubscription.close();
      container.dispose();
      await artworkRepository.dispose();
      await artistRepository.dispose();
    });

    await pumpEventQueue();
    final artworkState = container.read(artworkByIdProvider('met_1001'));
    final artistState = container.read(
      artistByIdProvider('artist_ada_example'),
    );

    expect(artworkState.value?.artworkId, 'met_1001');
    expect(artistState.value?.artistId, 'artist_ada_example');
  });

  test('artist catalog exposes success and failure states', () async {
    final repository = FakeArtistRepository()
      ..catalog = [sampleArtist(name: 'Loaded artist')];
    final container = ProviderContainer(
      overrides: [
        authenticated(),
        artistRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);

    final subscription = container.listen(
      artistCatalogProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    expect(
      (await container.read(artistCatalogProvider.future)).single.name,
      'Loaded artist',
    );

    repository.catalogError = StateError('offline');
    container.invalidate(artistCatalogProvider);
    await pumpEventQueue();
    expect(container.read(artistCatalogProvider).hasError, isTrue);
  });

  test('catalog and detail providers reset across authentication changes',
      () async {
    final auth = StreamController<AppUser?>();
    final repository = FakeArtworkRepository()
      ..catalog = [sampleArtwork(artworkId: 'met_auth_1')]
      ..artwork = sampleArtwork(artworkId: 'met_auth_1');
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => auth.stream),
        artworkRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final catalogSubscription = container.listen(
      artworkCatalogProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    final detailSubscription = container.listen(
      artworkByIdProvider('met_auth_1'),
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      catalogSubscription.close();
      detailSubscription.close();
      container.dispose();
      await auth.close();
      await repository.dispose();
    });

    auth.add(const AppUser(uid: 'alice', email: 'alice@example.com'));
    await pumpEventQueue();
    expect(
      container.read(artworkCatalogProvider).value?.single.artworkId,
      'met_auth_1',
    );
    expect(
      container.read(artworkByIdProvider('met_auth_1')).value?.artworkId,
      'met_auth_1',
    );

    auth.add(null);
    await pumpEventQueue();
    expect(container.read(artworkCatalogProvider).value, isEmpty);
    expect(container.read(artworkByIdProvider('met_auth_1')).value, isNull);

    auth.add(const AppUser(uid: 'bob', email: 'bob@example.com'));
    await pumpEventQueue();
    expect(
      container.read(artworkCatalogProvider).value?.single.artworkId,
      'met_auth_1',
    );
    expect(
      container.read(artworkByIdProvider('met_auth_1')).value?.artworkId,
      'met_auth_1',
    );
  });
}
