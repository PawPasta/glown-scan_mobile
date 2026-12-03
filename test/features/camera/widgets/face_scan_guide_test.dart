import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/features/camera/widgets/face_scan_guide.dart';

void main() {
  test('framing rejects small, off-centre and turned faces', () {
    const image = Size(400, 600);
    const centred = Rect.fromLTWH(100, 120, 200, 320);
    expect(FaceFrameRules.accepts(centred, image), isTrue);
    expect(
      FaceFrameRules.accepts(const Rect.fromLTWH(180, 250, 40, 60), image),
      isFalse,
    );
    expect(
      FaceFrameRules.accepts(const Rect.fromLTWH(0, 40, 120, 180), image),
      isFalse,
    );
    expect(FaceFrameRules.accepts(centred, image, yaw: 30), isFalse);
    expect(FaceFrameRules.accepts(centred, image, roll: -30), isFalse);
  });

  testWidgets('a detected face enables manual capture without taking a photo', (
    tester,
  ) async {
    var captures = 0;
    Widget view(bool ready) => MaterialApp(
      home: Scaffold(
        body: FaceScanGuide(
          preview: const ColoredBox(color: Colors.grey),
          ready: ready,
          initializing: false,
          capturing: false,
          onTakePhoto: () => captures++,
        ),
      ),
    );
    await tester.pumpWidget(view(false));
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.pumpWidget(view(true));
    await tester.pump(const Duration(seconds: 3));
    expect(captures, 0);
    expect(find.text('Ready to capture'), findsOneWidget);
    expect(
      tester
          .widget<CustomPaint>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is CustomPaint && widget.painter is FaceScanPainter,
            ),
          )
          .painter,
      isA<FaceScanPainter>().having((painter) => painter.ready, 'ready', true),
    );
    await tester.tap(find.text('Take photo'));
    expect(captures, 1);
  });

  testWidgets('capture stays reachable on narrow screens with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: Scaffold(
            body: FaceScanGuide(
              preview: const SizedBox(),
              ready: true,
              initializing: false,
              capturing: false,
              onTakePhoto: () {},
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Take photo'));
    expect(tester.takeException(), isNull);
  });
}
