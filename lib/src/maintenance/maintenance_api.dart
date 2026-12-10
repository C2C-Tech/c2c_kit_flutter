import 'dart:convert';
import 'dart:developer';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../api/models.dart';

/// Calls the maintenance backend (`https://servermaintenance.vercel.app`).
class C2cMaintenanceApi {
  C2cMaintenanceApi._();

  static const String baseUrl = 'https://servermaintenance.vercel.app';

  static Map<String, String> _headers(String? accessToken) {
    return <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };
  }

  static Future<C2cKitApiResponse> post({
    required String path,
    Map<String, dynamic> body = const <String, dynamic>{},
    String? accessToken,
  }) async {
    final String normalized = path.startsWith('/') ? path : '/$path';
    final Uri uri = Uri.parse('$baseUrl$normalized');
    log('post: $uri');
    try {
      final http.Response response = await http.post(
        uri,
        headers: _headers(accessToken),
        body: jsonEncode(body),
      );
      log('response: $normalized ${response.statusCode} -> ${response.body}');
      final dynamic data = response.body.isEmpty
          ? null
          : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return C2cKitApiResponse(
          isOk: true,
          statusCode: response.statusCode,
          data: data,
        );
      }
      String message = 'Request failed';
      if (data is Map) {
        message = (data['message'] ?? data['error'] ?? message).toString();
      }
      return C2cKitApiResponse(
        isOk: false,
        statusCode: response.statusCode,
        data: data,
        errorMessage: message,
      );
    } catch (error, stack) {
      log(error.toString());
      log(stack.toString());
      return C2cKitApiResponse(
        isOk: false,
        statusCode: 0,
        errorMessage: error.toString(),
      );
    }
  }

  /// Completes maintenance profile setup (`POST /register`).
  static Future<C2cKitApiResponse> registerUser({
    required String accessToken,
    required Map<String, dynamic> body,
  }) {
    return post(path: '/register', body: body, accessToken: accessToken);
  }

  /// Uploads one company PDF via the services presign flow.
  ///
  /// Returns false when any step fails. Registration still owns the result.
  static Future<bool> uploadServicePdf({
    required String accessToken,
    required Uint8List bytes,
    required String filename,
  }) async {
    try {
      const String mimeType = 'application/pdf';
      final String storedName =
          '${DateTime.now().microsecondsSinceEpoch}_'
          '${math.Random().nextInt(1 << 32)}'
          '.pdf';

      final C2cKitApiResponse uploadUrl = await post(
        path: '/services/get_upload_url',
        accessToken: accessToken,
        body: <String, dynamic>{
          'filename': storedName,
          'file_type': mimeType,
          'size': bytes.length.toString(),
          'user_id': '',
        },
      );
      if (!uploadUrl.isOk || uploadUrl.data is! Map) return false;

      final Map<dynamic, dynamic> data =
          uploadUrl.data as Map<dynamic, dynamic>;
      final String? presignedUrl = data['upload_url']?.toString();
      final String? s3Key = data['s3_key']?.toString();
      if (presignedUrl == null || s3Key == null) return false;

      final http.Response s3 = await http.put(
        Uri.parse(presignedUrl),
        headers: const <String, String>{'Content-Type': mimeType},
        body: bytes,
      );
      if (s3.statusCode != 200 && s3.statusCode != 204) return false;

      final C2cKitApiResponse confirm = await post(
        path: '/services/confirm_upload',
        accessToken: accessToken,
        body: <String, dynamic>{
          'filename': filename.isEmpty ? storedName : filename,
          'size': bytes.length,
          'media_type': mimeType,
          's3_key': s3Key,
          'user_id': '',
        },
      );
      return confirm.isOk;
    } catch (error, stack) {
      log('service upload failed: $error');
      log(stack.toString());
      return false;
    }
  }
}
