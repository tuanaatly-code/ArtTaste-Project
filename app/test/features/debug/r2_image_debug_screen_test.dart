import 'package:arttaste/features/catalog/presentation/artwork_image.dart';
import 'package:arttaste/features/debug/presentation/r2_image_debug_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('debug R2 screen renders the exact production widget', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: R2ImageDebugScreen()),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );

    expect(image.imageUrl, debugR2ImageUrl);
    expect(image.httpHeaders, artworkImageHeaders);
    expect(image.fit, BoxFit.contain);
    expect(find.text('R2 image check'), findsOneWidget);
    expect(find.text('Amanari — Ithaka Darin Pappas'), findsOneWidget);
  });

  testWidgets('debug frame uses the source aspect and fits the whole image', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: R2ImageDebugScreen()),
    );

    final frameSize = tester.getSize(find.byType(AspectRatio));
    expect(
      frameSize.aspectRatio,
      closeTo(debugR2ImageAspectRatio, 0.001),
    );

    final fitted = applyBoxFit(
      BoxFit.contain,
      Size(
        debugR2ImageWidth.toDouble(),
        debugR2ImageHeight.toDouble(),
      ),
      frameSize,
    );
    expect(fitted.destination.width, lessThanOrEqualTo(frameSize.width));
    expect(fitted.destination.height, lessThanOrEqualTo(frameSize.height));
  });
}
