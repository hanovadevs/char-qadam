import 'package:url_launcher/url_launcher.dart';
import '../config/env_config.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthConsent {
  static const key = 'stepsy_step_data_consent_v1';
  static Future<bool> hasConsent() async =>
      (await SharedPreferences.getInstance()).getBool(key) == true;

  static Future<bool> request(
    BuildContext context, {
    bool guest = false,
  }) async {
    if (await hasConsent()) return true;
    if (!context.mounted) return false;
    final accepted =
        await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Step tracking & rewards'),
            content: SingleChildScrollView(
              child: Text(
                guest
                    ? 'Count steps on this phone, even offline. Stepsy uses your motion sensor and, when allowed, Health Connect or Apple Health.\n\n'
                          'Background counting shows a notification with Stop tracking. Phone settings can limit it.\n\n'
                          'Guest steps stay on this phone. If you create an account, eligible steps can be synced to calculate points. You can revoke access in phone settings.'
                    : 'Count steps offline using your phone sensor and, when allowed, Health Connect or Apple Health.\n\n'
                          'When online, we send daily totals, dates and sources to calculate points, history and leaderboards.\n\n'
                          'Background tracking shows a notification with Stop tracking. Phone settings can limit it.\n\n'
                          'AI receives only questions you submit. You can decline, revoke permissions in Settings, or delete your account in You.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => launchUrl(
                  Uri.parse(EnvConfig.privacyPolicyUrl),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text('Privacy policy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not now'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Agree & continue'),
              ),
            ],
          ),
        ) ??
        false;
    if (accepted) {
      await (await SharedPreferences.getInstance()).setBool(key, true);
    }
    return accepted;
  }
}
