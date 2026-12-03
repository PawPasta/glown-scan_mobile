import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class FaceFrameRules {
  static bool accepts(Rect bounds, Size image, {double? yaw, double? roll}) {
    if (image.isEmpty) return false;
    final x = bounds.center.dx / image.width;
    final y = bounds.center.dy / image.height;
    return bounds.width / image.width >= .25 &&
        bounds.height / image.height >= .25 &&
        bounds.left >= 0 &&
        bounds.top >= 0 &&
        bounds.right <= image.width &&
        bounds.bottom <= image.height &&
        x >= .35 &&
        x <= .65 &&
        y >= .30 &&
        y <= .70 &&
        (yaw == null || yaw.abs() <= 18) &&
        (roll == null || roll.abs() <= 18);
  }
}

class FaceScanGuide extends StatelessWidget {
  const FaceScanGuide({
    required this.preview,
    required this.ready,
    required this.initializing,
    required this.capturing,
    required this.onTakePhoto,
    super.key,
  });
  final Widget preview;
  final bool ready, initializing, capturing;
  final VoidCallback onTakePhoto;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your photo, your choice',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Use even lighting and centre one face inside the oval. Tap the button when you are ready.',
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: math.max(180, math.min(520, constraints.maxHeight - 260)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  preview,
                  IgnorePointer(
                    child: CustomPaint(painter: FaceScanPainter(ready: ready)),
                  ),
                  if (initializing)
                    const Center(child: CircularProgressIndicator()),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Icon(
                  ready ? Icons.check_circle_outline : Icons.face_outlined,
                  color: ready ? FaceScanPainter.readyColor : AppTheme.deepRose,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    initializing
                        ? 'Starting camera…'
                        : ready
                        ? 'Ready to capture'
                        : 'Centre your face and hold still',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: ready && !initializing && !capturing
                ? onTakePhoto
                : null,
            icon: const Icon(Icons.camera_alt_outlined),
            label: Text(capturing ? 'Taking photo…' : 'Take photo'),
          ),
        ],
      ),
    ),
  );
}

class FaceScanPainter extends CustomPainter {
  const FaceScanPainter({required this.ready});
  final bool ready;
  static const readyColor = Color(0xFF26834A);
  static Rect ovalRect(Size size) => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: size.width * .86,
    height: math.min(size.height * .90, size.width * 1.20),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final oval = ovalRect(size);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(oval),
      Paint()..color = const Color(0x9933272D),
    );
    canvas.drawOval(
      oval,
      Paint()
        ..color = ready ? readyColor : AppTheme.paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(covariant FaceScanPainter oldDelegate) =>
      ready != oldDelegate.ready;
}
