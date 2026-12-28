import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/config/env_config.dart';

int? googleSignInStatus(PlatformException error) {
  final text =
      '${error.message ?? ''} ${error.details is String ? error.details : ''}';
  final match = RegExp(
    r'(?:ApiException|com\.google\.android\.gms\.[\w.$]+|status(?:Code)?)[\s:=]+(\d+)',
    caseSensitive: false,
  ).firstMatch(text);
  return match == null ? null : int.tryParse(match.group(1)!);
}

String googleSignInError(PlatformException error) {
  final message = error.message ?? '';
  final status = googleSignInStatus(error);
  if (status == 10 || RegExp(r'(Api10\b|DEVELOPER_ERROR)').hasMatch(message)) {
    return 'Google sign-in needs an app configuration update. Please use email sign-in for now.';
  }
  if (status == 7 ||
      error.code == 'network_error' ||
      message.contains('NETWORK_ERROR')) {
    return 'Could not connect to Google. Check your connection and try again.';
  }
  if (status == 17 || message.contains('API_NOT_CONNECTED')) {
    return 'Google sign-in is unavailable on this phone. Update Google Play services or use email sign-in.';
  }
  if (status == 12502) {
    return 'Google sign-in is already open. Finish that request and try again.';
  }
  if (status == 12500) {
    return 'Google could not authorize sign-in. Please use email sign-in for now.';
  }
  return 'Google sign-in could not finish. Please try again.';
}

class GoogleAuthService {
  static final _client = GoogleSignIn(
    serverClientId: EnvConfig.googleClientId,
    scopes: const ['email', 'profile'],
  );

  static Future<({String token, String? name, String? photo})?> signIn() async {
    var stage = 'account_chooser';
    try {
      // Always show the account chooser after logout or a rejected account.
      try {
        await _client.signOut();
      } on PlatformException {
        // A stale local session must not prevent opening the account chooser.
      }
      final account = await _client.signIn();
      if (account == null) return null;
      stage = 'id_token';
      final authentication = await account.authentication;
      final token = authentication.idToken;
      if (token == null || token.isEmpty) {
        throw Exception(
          'Google did not return a sign-in token. Please try again.',
        );
      }
      return (token: token, name: account.displayName, photo: account.photoUrl);
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled' || googleSignInStatus(e) == 12501) {
        return null;
      }
      // Log only the SDK category/status, never exception details or tokens.
      final safeCode =
          RegExp(r'[a-zA-Z0-9_-]{1,64}').firstMatch(e.code)?.group(0) ??
          'unknown';
      debugPrint(
        'Stepsy Google sign-in: stage=$stage code=$safeCode status=${googleSignInStatus(e) ?? 'unknown'}',
      );
      throw Exception(googleSignInError(e));
    }
  }
}
