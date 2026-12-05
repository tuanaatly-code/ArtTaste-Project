import 'package:arttaste/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('discovery outlines are subtle, distinct, and absent for For You', () {
    expect(discoveryOutlineForSection('for_you'), isNull);
    expect(discoveryOutlineForSection(null), isNull);

    final newToArtTaste = discoveryOutlineForSection('new_to_arttaste');
    final beyond = discoveryOutlineForSection('beyond_familiar');
    expect(newToArtTaste, isNotNull);
    expect(beyond, isNotNull);
    expect(newToArtTaste, isNot(beyond));
    expect(newToArtTaste!.computeLuminance(), lessThan(0.8));
    expect(beyond!.computeLuminance(), lessThan(0.8));
  });
}
