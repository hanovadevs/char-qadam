import 'package:dio/dio.dart';

/// Short messages suitable for screens, sheets and snackbars.
String userError(Object error) {
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'The connection is taking too long. Please try again.';
      case DioExceptionType.connectionError:
        return 'Unable to connect. Check your internet and try again.';
      case DioExceptionType.cancel:
        return 'Request cancelled. Please try again.';
      case DioExceptionType.badCertificate:
        return 'Could not connect securely. Please try again later.';
      default:
        break;
    }
    final status = error.response?.statusCode;
    if (status != null && status >= 500) {
      return 'Service is temporarily unavailable. Please try again later.';
    }
    if (status == 429) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (status == 401) return 'Please log in again to continue.';
    final data = error.response?.data;
    if (data is Map && data['detail'] is String) {
      return _safe(data['detail'] as String);
    }
    return 'Could not complete this request. Please try again.';
  }
  return _safe(error.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''));
}

String _safe(String text) {
  final technical = RegExp(
    r'DioException|SocketException|HandshakeException|TimeoutException|FormatException|TypeError|StackTrace|RequestOptions|SQL|Traceback|https?://|Unexpected.*error|Server error|Network error|0:00:',
    caseSensitive: false,
  );
  if (text.trim().isEmpty || text.length > 200 || technical.hasMatch(text)) {
    return 'Could not connect right now. Please try again.';
  }
  return text;
}

/// Keep HTTP metadata for retry/auth logic while making wrapped errors readable.
class UserFacingDioException extends DioException {
  UserFacingDioException(DioException original)
    : super(
        requestOptions: original.requestOptions,
        response: original.response,
        type: original.type,
        error: original.error,
        stackTrace: original.stackTrace,
        message: userError(original),
      );

  @override
  String toString() => message ?? 'Please try again.';
}
