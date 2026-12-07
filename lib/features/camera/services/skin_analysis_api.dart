import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../skin/services/skin_care_api.dart';
import 'skin_analysis_live_updates.dart';

class SkinAnalysisConsentInfo {
  const SkinAnalysisConsentInfo({
    required this.consentVersion,
    required this.aiProvider,
    required this.providerName,
    required this.disclosureText,
  });

  final String consentVersion;
  final String aiProvider;
  final String providerName;
  final String disclosureText;

  factory SkinAnalysisConsentInfo.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['consentVersion'] is! String ||
        value['aiProvider'] is! String ||
        value['providerName'] is! String ||
        value['disclosureText'] is! String) {
      throw const ApiException(
        'The skin-analysis consent information is invalid.',
        kind: ApiErrorKind.invalidResponse,
      );
    }
    return SkinAnalysisConsentInfo(
      consentVersion: value['consentVersion'] as String,
      aiProvider: value['aiProvider'] as String,
      providerName: value['providerName'] as String,
      disclosureText: value['disclosureText'] as String,
    );
  }
}

class SkinAnalysisUploadIntent {
  const SkinAnalysisUploadIntent({
    required this.publicId,
    required this.timestamp,
    required this.signature,
    required this.apiKey,
    required this.cloudName,
    required this.consentVersion,
    required this.aiProvider,
  });
  final String publicId;
  final int timestamp;
  final String signature;
  final String apiKey;
  final String cloudName;
  final String consentVersion;
  final String aiProvider;

  factory SkinAnalysisUploadIntent.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['publicId'] is! String ||
        value['timestamp'] is! int ||
        value['signature'] is! String ||
        value['apiKey'] is! String ||
        value['cloudName'] is! String ||
        value['consentVersion'] is! String ||
        value['aiProvider'] is! String) {
      throw const ApiException(
        'The skin-analysis upload intent is invalid.',
        kind: ApiErrorKind.invalidResponse,
      );
    }
    return SkinAnalysisUploadIntent(
      publicId: value['publicId'] as String,
      timestamp: value['timestamp'] as int,
      signature: value['signature'] as String,
      apiKey: value['apiKey'] as String,
      cloudName: value['cloudName'] as String,
      consentVersion: value['consentVersion'] as String,
      aiProvider: value['aiProvider'] as String,
    );
  }
}

enum AnalysisUploadStage { preparing, uploading, submitting }

class SkinAnalysisApi {
  SkinAnalysisApi({
    ApiClient? apiClient,
    http.Client? cloudinaryClient,
    SkinAnalysisLiveUpdatesContract? liveUpdates,
    this.uploadTimeout = const Duration(seconds: 60),
  }) : _apiClient = apiClient ?? ApiClient(),
       _cloudinaryClient = cloudinaryClient ?? http.Client(),
       _liveUpdates = liveUpdates ?? SkinAnalysisLiveUpdates();
  final ApiClient _apiClient;
  final http.Client _cloudinaryClient;
  final SkinAnalysisLiveUpdatesContract _liveUpdates;
  final Duration uploadTimeout;

  Future<SkinAnalysisConsentInfo> getConsentInfo() async =>
      SkinAnalysisConsentInfo.fromJson(
        (await _apiClient.get(
          ApiEndpoints.skinAnalysisConsentInfo,
          requiresAuth: true,
        )).data,
      );

  Future<SkinAnalysisSession> analyze(
    XFile image, {
    required bool consentAccepted,
    required SkinAnalysisConsentInfo consentInfo,
    String? idempotencyKey,
    void Function(AnalysisUploadStage)? onProgress,
  }) async {
    if (!consentAccepted) {
      throw const ApiException(
        'Consent is required before uploading a face photo.',
        kind: ApiErrorKind.validation,
      );
    }
    onProgress?.call(AnalysisUploadStage.preparing);
    final intent = SkinAnalysisUploadIntent.fromJson(
      (await _apiClient.post(
        ApiEndpoints.skinAnalysisUploadIntent,
        requiresAuth: true,
        json: const {'consentAccepted': true},
      )).data,
    );
    if (intent.consentVersion != consentInfo.consentVersion ||
        intent.aiProvider != consentInfo.aiProvider) {
      throw const ApiException(
        'The analysis provider or consent notice changed. Review the updated notice and try again.',
        kind: ApiErrorKind.validation,
      );
    }
    final bytes = await image.readAsBytes();
    if (bytes.isEmpty) {
      throw const ApiException(
        'The captured photo is empty.',
        kind: ApiErrorKind.validation,
      );
    }
    final upload =
        http.MultipartRequest(
            'POST',
            Uri.https(
              'api.cloudinary.com',
              '/v1_1/${Uri.encodeComponent(intent.cloudName)}/image/upload',
            ),
          )
          ..fields['public_id'] = intent.publicId
          ..fields['timestamp'] = '${intent.timestamp}'
          ..fields['signature'] = intent.signature
          ..fields['api_key'] = intent.apiKey
          ..files.add(
            http.MultipartFile.fromBytes(
              'file',
              Uint8List.fromList(bytes),
              filename: image.name.isEmpty ? 'skin-scan.jpg' : image.name,
            ),
          );
    final http.Response cloudinaryResponse;
    try {
      onProgress?.call(AnalysisUploadStage.uploading);
      cloudinaryResponse = await http.Response.fromStream(
        await _cloudinaryClient.send(upload).timeout(uploadTimeout),
      ).timeout(uploadTimeout);
    } on TimeoutException {
      throw const ApiException(
        'Photo upload timed out. Please try again.',
        kind: ApiErrorKind.timeout,
      );
    } on http.ClientException {
      throw const ApiException(
        'Photo upload failed. Check your connection and try again.',
        kind: ApiErrorKind.network,
      );
    }
    final uploaded = _decodeCloudinaryResponse(cloudinaryResponse);
    if (cloudinaryResponse.statusCode < 200 ||
        cloudinaryResponse.statusCode >= 300) {
      final error = uploaded['error'];
      throw ApiException(
        error is Map<String, dynamic> && error['message'] is String
            ? error['message'] as String
            : 'Cloudinary could not upload the image.',
        statusCode: cloudinaryResponse.statusCode,
      );
    }
    final publicId = uploaded['public_id'];
    final version = uploaded['version'];
    final signature = uploaded['signature'];
    final secureUrl = uploaded['secure_url'];
    if (publicId is! String ||
        version is! int ||
        signature is! String ||
        secureUrl is! String) {
      throw const ApiException(
        'Cloudinary did not return the data needed to analyze this photo.',
        kind: ApiErrorKind.invalidResponse,
      );
    }
    onProgress?.call(AnalysisUploadStage.submitting);
    return SkinAnalysisSession.fromJson(
      (await _apiClient.post(
        ApiEndpoints.skinAnalysisAnalyze,
        requiresAuth: true,
        extraHeaders: {
          'Idempotency-Key': idempotencyKey ?? newIdempotencyKey(),
        },
        json: {
          'publicId': publicId,
          'version': version,
          'signature': signature,
          'secureUrl': secureUrl,
        },
      )).data,
    );
  }

  Future<SkinAnalysisSession> getStatus(String sessionId) async =>
      SkinAnalysisSession.fromJson(
        (await _apiClient.get(
          '${ApiEndpoints.skinAnalysis}/$sessionId',
          requiresAuth: true,
        )).data,
      );

  Stream<SkinAnalysisLiveEvent> watchStatus(String sessionId) =>
      _liveUpdates.watch(sessionId);

  Map<String, dynamic> _decodeCloudinaryResponse(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      return decoded;
    } on FormatException {
      throw ApiException(
        'Cloudinary returned an invalid response.',
        statusCode: response.statusCode,
        kind: ApiErrorKind.invalidResponse,
      );
    }
  }

  static String newIdempotencyKey() {
    final random = Random.secure();
    String segment(int length) => List.generate(
      length,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    return '${segment(8)}-${segment(4)}-4${segment(3)}-${segment(4)}-${segment(12)}';
  }

  void close() {
    _apiClient.close();
    _cloudinaryClient.close();
    _liveUpdates.close();
  }
}
