import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../skin/pages/analysis_detail_page.dart';
import '../../skin/services/skin_care_api.dart';
import '../widgets/face_scan_guide.dart';
import '../services/skin_analysis_api.dart';

class CameraAnalysisPage extends StatefulWidget {
  const CameraAnalysisPage({
    this.skinAnalysisApi,
    this.onOpenHistory,
    super.key,
  });
  final VoidCallback? onOpenHistory;
  final SkinAnalysisApi? skinAnalysisApi;

  @override
  State<CameraAnalysisPage> createState() => _CameraAnalysisPageState();
}

enum _CameraStage { scanning, review, analyzing, result, error }

class _CameraAnalysisPageState extends State<CameraAnalysisPage> {
  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };
  static const _stableFramesToCapture = 6;

  FaceDetector? _faceDetector;
  CameraController? _cameraController;
  SkinAnalysisApi? _ownedSkinAnalysisApi;
  SkinAnalysisApi get _skinAnalysisApi =>
      widget.skinAnalysisApi ?? (_ownedSkinAnalysisApi ??= SkinAnalysisApi());
  _CameraStage _stage = _CameraStage.scanning;
  bool _isInitializing = true;
  bool _isProcessingImage = false;
  bool _isCapturing = false;
  int _stableFaceFrames = 0;
  String? _errorMessage;
  XFile? _capturedImage;
  Uint8List? _capturedBytes;
  String? _analysisIdempotencyKey;
  SkinAnalysisSession? _session;
  AnalysisUploadStage _uploadStage = AnalysisUploadStage.preparing;
  bool _requestingConsent = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeCamera());
  }

  @override
  void dispose() {
    final controller = _cameraController;
    if (controller != null) unawaited(controller.dispose());
    final detector = _faceDetector;
    if (detector != null) unawaited(detector.close());
    _ownedSkinAnalysisApi?.close();
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    if (mounted) {
      setState(() {
        _stage = _CameraStage.scanning;
        _isInitializing = true;
        _errorMessage = null;
        _stableFaceFrames = 0;
      });
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      _setError('Live face scanning is currently available on Android.');
      return;
    }
    try {
      _faceDetector ??= FaceDetector(
        options: FaceDetectorOptions(
          enableTracking: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _setError('No camera is available on this device.');
        return;
      }
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final oldController = _cameraController;
      if (oldController != null) await oldController.dispose();
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      _cameraController = controller;
      await controller.initialize();
      if (!mounted) {
        return;
      }
      await controller.startImageStream(_processCameraImage);
      if (mounted) setState(() => _isInitializing = false);
    } on CameraException catch (error) {
      _setError(_cameraErrorMessage(error));
    } catch (error) {
      _setError('Could not start the camera. Please try again.');
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isProcessingImage || _isCapturing || _stage != _CameraStage.scanning) {
      return;
    }
    final controller = _cameraController;
    final detector = _faceDetector;
    if (controller == null || detector == null) return;
    final inputImage = _inputImageFromCameraImage(image, controller);
    if (inputImage == null) return;
    _isProcessingImage = true;
    try {
      final faces = await detector.processImage(inputImage);
      if (!mounted || _stage != _CameraStage.scanning) return;
      final rotated =
          inputImage.metadata!.rotation == InputImageRotation.rotation90deg ||
          inputImage.metadata!.rotation == InputImageRotation.rotation270deg;
      final size = rotated
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());
      final validFace =
          faces.length == 1 &&
          FaceFrameRules.accepts(
            faces.single.boundingBox,
            size,
            yaw: faces.single.headEulerAngleY,
            roll: faces.single.headEulerAngleZ,
          );
      setState(() {
        _stableFaceFrames = validFace
            ? (_stableFaceFrames + 1).clamp(0, _stableFramesToCapture)
            : 0;
      });
    } catch (error) {
      _setError('Face detection could not continue. Please try again.');
    } finally {
      _isProcessingImage = false;
    }
  }

  Future<void> _takePhoto() async {
    if (_isCapturing ||
        !mounted ||
        _stableFaceFrames < _stableFramesToCapture) {
      return;
    }
    setState(() => _isCapturing = true);
    try {
      final controller = _cameraController;
      if (controller == null || !controller.value.isInitialized) return;
      await controller.stopImageStream();
      final image = await controller.takePicture();
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _capturedImage = image;
        _capturedBytes = bytes;
        _analysisIdempotencyKey = SkinAnalysisApi.newIdempotencyKey();
        _stage = _CameraStage.review;
        _stableFaceFrames = 0;
      });
    } on CameraException catch (error) {
      _setError(_cameraErrorMessage(error));
    } catch (error) {
      _setError('Could not capture the photo. Please try again.');
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _retake() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      await _initializeCamera();
      return;
    }
    setState(() {
      _capturedImage = null;
      _capturedBytes = null;
      _analysisIdempotencyKey = null;
      _session = null;
      _errorMessage = null;
      _stage = _CameraStage.scanning;
      _stableFaceFrames = 0;
    });
    try {
      await controller.startImageStream(_processCameraImage);
    } on CameraException catch (error) {
      _setError(_cameraErrorMessage(error));
    }
  }

  Future<void> _analyze() async {
    final image = _capturedImage;
    if (image == null || _requestingConsent) return;
    setState(() => _requestingConsent = true);
    try {
      final consentInfo = await _skinAnalysisApi.getConsentInfo();
      if (!mounted) return;
      final consent = await _requestConsent(consentInfo);
      if (!consent || !mounted) return;
      setState(() {
        _uploadStage = AnalysisUploadStage.preparing;
        _stage = _CameraStage.analyzing;
      });
      final session = await _skinAnalysisApi.analyze(
        image,
        consentAccepted: true,
        consentInfo: consentInfo,
        idempotencyKey: _analysisIdempotencyKey ??=
            SkinAnalysisApi.newIdempotencyKey(),
        onProgress: (stage) {
          if (mounted) setState(() => _uploadStage = stage);
        },
      );
      if (!mounted) return;
      setState(() {
        _session = session;
        _stage = _CameraStage.result;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (_) {
      _setError('GlowScan AI could not submit this photo. Please try again.');
    } finally {
      if (mounted) setState(() => _requestingConsent = false);
    }
  }

  Future<bool> _requestConsent(SkinAnalysisConsentInfo consentInfo) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Use your face photo?'),
          content: Text(
            '${consentInfo.disclosureText}\n\nAI provider: ${consentInfo.providerName}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('I agree'),
            ),
          ],
        ),
      ) ??
      false;

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _errorMessage = message;
      _isInitializing = false;
      _stage = _CameraStage.error;
    });
  }

  String _cameraErrorMessage(CameraException error) => switch (error.code) {
    'CameraAccessDenied' =>
      'Camera permission was denied. Allow camera access and try again.',
    'CameraAccessDeniedWithoutPrompt' => 'Camera permission is disabled. Enable it in Android Settings and try again.',
    'CameraAccessRestricted' => 'Camera access is restricted on this device.',
    _ => 'Could not use the camera. Please try again.',
  };

  InputImage? _inputImageFromCameraImage(
    CameraImage image,
    CameraController controller,
  ) {
    if (image.format.group != ImageFormatGroup.nv21 ||
        image.planes.length != 1) {
      return null;
    }
    final orientation = _orientations[controller.value.deviceOrientation];
    if (orientation == null) return null;
    final camera = controller.description;
    final degrees = camera.lensDirection == CameraLensDirection.front
        ? (camera.sensorOrientation + orientation) % 360
        : (camera.sensorOrientation - orientation + 360) % 360;
    final rotation = InputImageRotationValue.fromRawValue(degrees);
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (rotation == null || format != InputImageFormat.nv21) return null;
    return InputImage.fromBytes(
      bytes: image.planes.first.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format!,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _CameraStage.review => _ReviewView(
      imageBytes: _capturedBytes!,
      onRetake: _retake,
      onAnalyze: _analyze,
      busy: _requestingConsent,
    ),
    _CameraStage.analyzing => _AnalyzingView(stage: _uploadStage),
    _CameraStage.result => AnalysisSessionView(
      key: ValueKey(_session!.id),
      initial: _session!,
      loadSession: _skinAnalysisApi.getStatus,
      events: _skinAnalysisApi.watchStatus(_session!.id).map<void>((_) {}),
      onOpenHistory: widget.onOpenHistory,
      onNewScan: _retake,
    ),
    _CameraStage.error => _ErrorView(
      message: _errorMessage ?? 'The camera is unavailable.',
      onRetry: _initializeCamera,
    ),
    _CameraStage.scanning => FaceScanGuide(
      preview: _cameraController?.value.isInitialized == true
          ? CameraPreview(_cameraController!)
          : const ColoredBox(color: AppTheme.sand),
      initializing: _isInitializing,
      capturing: _isCapturing,
      ready: _stableFaceFrames >= _stableFramesToCapture,
      onTakePhoto: _takePhoto,
    ),
  };
}

class _ReviewView extends StatelessWidget {
  const _ReviewView({
    required this.imageBytes,
    required this.onRetake,
    required this.onAnalyze,
    required this.busy,
  });
  final Uint8List imageBytes;
  final VoidCallback onRetake;
  final VoidCallback onAnalyze;
  final bool busy;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Review your photo',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Use this photo for your skin analysis, or take it again.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(imageBytes, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: busy ? null : onAnalyze,
          icon: const Icon(Icons.auto_awesome),
          label: Text(
            busy ? 'Loading consent notice...' : 'Analyze with GlowScan AI',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: busy ? null : onRetake,
          child: const Text('Retake photo'),
        ),
      ],
    ),
  );
}

class _AnalyzingView extends StatelessWidget {
  const _AnalyzingView({required this.stage});
  final AnalysisUploadStage stage;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(
        'Preparing your analysis',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 20),
      const LinearProgressIndicator(semanticsLabel: 'Submitting photo'),
      const SizedBox(height: 20),
      for (final item in AnalysisUploadStage.values)
        ListTile(
          leading: Icon(
            item.index < stage.index
                ? Icons.check_circle_outline
                : item == stage
                ? Icons.hourglass_top
                : Icons.circle_outlined,
          ),
          title: Text(switch (item) {
            AnalysisUploadStage.preparing => 'Preparing secure upload',
            AnalysisUploadStage.uploading => 'Uploading your photo',
            AnalysisUploadStage.submitting => 'Submitting analysis',
          }),
          subtitle: Text(
            item == stage
                ? 'In progress'
                : item.index < stage.index
                ? 'Done'
                : 'Next',
          ),
        ),
      const SizedBox(height: 16),
      const Text(
        'Keep this screen open until your photo is submitted. Once it is queued, you can view it later in Analysis.',
      ),
    ],
  );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
