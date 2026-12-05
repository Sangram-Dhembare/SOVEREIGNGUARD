import 'package:dio/dio.dart';

import '../error/failure.dart';
import '../error/result.dart';

/// HTTP client communicating with the SovereignGuard Node.js Agent Bridge.
class BridgeApiClient {
  BridgeApiClient({required this._dio, required String baseUrl})
      : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  final Dio _dio;
  final String _baseUrl;

  Future<Result<Map<String, dynamic>, Failure>> getJson(String path) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('$_baseUrl$path');
      return Success(response.data ?? const <String, dynamic>{});
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } catch (e) {
      return Err(UnexpectedFailure('Unexpected GET $path error: $e', cause: e));
    }
  }

  Future<Result<Map<String, dynamic>, Failure>> postJson(
    String path, {
    Map<String, dynamic> body = const <String, dynamic>{},
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '$_baseUrl$path',
        data: body,
      );
      return Success(response.data ?? const <String, dynamic>{});
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } catch (e) {
      return Err(UnexpectedFailure('Unexpected POST $path error: $e', cause: e));
    }
  }

  Failure _mapDioError(DioException e) {
    final data = e.response?.data;
    final statusCode = e.response?.statusCode;
    final serverMessage = data is Map<String, dynamic>
        ? (data['error']?.toString() ?? e.message)
        : null;

    if (serverMessage != null && serverMessage.isNotEmpty) {
      return NetworkFailure(
        serverMessage,
        code: statusCode?.toString(),
        cause: e,
      );
    }

    final friendly = switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.connectionError =>
        'Cannot reach Agent Bridge at $_baseUrl. Ensure the bridge is running and check your Emulator / USB / LAN endpoint.',
      DioExceptionType.receiveTimeout =>
        'Agent Bridge at $_baseUrl took too long to respond (Tachi Signet confirmation or Gemini timed out).',
      DioExceptionType.sendTimeout =>
        'Timed out sending request to Agent Bridge at $_baseUrl.',
      DioExceptionType.badResponse =>
        'Agent Bridge at $_baseUrl returned HTTP ${statusCode ?? 'error'}.',
      _ => e.message ?? 'Bridge request failed ($e)',
    };

    return NetworkFailure(
      friendly,
      code: statusCode?.toString(),
      cause: e,
    );
  }
}
