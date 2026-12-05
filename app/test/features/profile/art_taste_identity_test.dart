import 'package:arttaste/features/profile/domain/art_taste_identity.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

UserPreferences prefs({
  List<String> movements = const [],
  List<String> artworkTypes = const [],
  List<String> colors = const [],
  List<String> themes = const [],
  List<String> periods = const [],
}) {
  return UserPreferences(
    movements: movements,
    artworkTypes: artworkTypes,
    colors: colors,
    themes: themes,
    periods: periods,
    version: 1,
  );
}

void main() {
  test('empty preferences get the curious beginner identity', () {
    expect(identifyArtTaste(UserPreferences.empty).id, 'curious_beginner');
  });

  test('Renaissance selection gets the Renaissance identity', () {
    final identity = identifyArtTaste(
      prefs(
        movements: ['renaissance'],
        artworkTypes: ['painting'],
        periods: ['renaissance'],
      ),
    );
    expect(identity.id, 'renaissance_romantic');
    expect(identity.title, 'The Renaissance Romantic');
  });

  test('nature and landscape get the Nature Seeker identity', () {
    final identity = identifyArtTaste(
      prefs(
        artworkTypes: ['painting'],
        themes: ['nature', 'landscape'],
      ),
    );
    expect(identity.id, 'nature_seeker');
  });

  test('abstract selection gets the Abstract Thinker identity', () {
    final identity = identifyArtTaste(
      prefs(
        movements: ['abstract_art'],
        artworkTypes: ['painting'],
        themes: ['abstract'],
      ),
    );
    expect(identity.id, 'abstract_thinker');
  });

  test('color-led preference gets the Color Dreamer identity', () {
    final identity = identifyArtTaste(
      prefs(
        artworkTypes: ['painting'],
        colors: ['warm', 'cool', 'pastel'],
      ),
    );
    expect(identity.id, 'color_dreamer');
  });

  test('a single movement produces a focused identity', () {
    expect(
      identifyArtTaste(
        prefs(movements: ['surrealism'], artworkTypes: ['painting']),
      ).id,
      'dreamlike_wanderer',
    );
  });

  test('Renaissance takes priority over nature on an overlap', () {
    final identity = identifyArtTaste(
      prefs(
        movements: ['renaissance'],
        artworkTypes: ['painting'],
        themes: ['nature'],
      ),
    );
    expect(identity.id, 'renaissance_romantic');
  });

  test('four active dimensions get the inclusive Eclectic identity', () {
    final identity = identifyArtTaste(
      prefs(
        movements: ['renaissance'],
        artworkTypes: ['painting'],
        colors: ['warm'],
        periods: ['renaissance'],
      ),
    );
    expect(identity.id, 'eclectic_explorer');
  });

  test('multiple uncategorized interests get Open-Minded Explorer', () {
    final identity = identifyArtTaste(
      prefs(
        artworkTypes: ['painting'],
        themes: ['portrait'],
        periods: ['modern'],
      ),
    );
    expect(identity.id, 'open_minded_explorer');
  });

  test('labels expose readable display names', () {
    expect(artTasteLabel('post_impressionism'), 'Post-Impressionism');
    expect(artTasteLabel('19th_century'), '19th Century');
    expect(artTasteLabel('digital_art'), 'Digital Art');
  });
}
