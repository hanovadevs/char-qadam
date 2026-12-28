import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android's native step service keeps a rolling seven day snapshot in prefs.
/// This helper exposes those readings to the UI and eventual API sync.
class LocalStepHistory {
  static const nativeKey = 'stepsy_native_steps_v1';
  static const _ownerKey = 'stepsy_step_history_owner_v1';
  static const _sinceKey = 'stepsy_step_history_since_v1';

  static String dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static Future<void> activate(String accountId, {DateTime? now}) async {
    if (accountId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getString(_ownerKey) == accountId) return;
    // Do not attach old device readings to a newly signed-in account.
    await prefs.setString(_ownerKey, accountId);
    await prefs.setString(_sinceKey, dateKey(now ?? DateTime.now()));
  }

  static Future<Map<String, int>> read(
    String accountId, {
    DateTime? now,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getString(_ownerKey) != accountId) return const {};
    final current = now ?? DateTime.now();
    final cutoff = DateTime(
      current.year,
      current.month,
      current.day,
    ).subtract(const Duration(days: 7));
    final since = prefs.getString(_sinceKey) ?? dateKey(current);
    final raw = prefs.getString(nativeKey);
    if (raw == null) return const {};
    try {
      final snapshot = jsonDecode(raw) as Map<String, dynamic>;
      final days = snapshot['days'] as Map<String, dynamic>? ?? const {};
      final result = <String, int>{};
      for (final entry in days.entries) {
        final day = DateTime.tryParse(entry.key);
        final steps = entry.value;
        if (day != null &&
            dateKey(day) == entry.key &&
            entry.key.compareTo(dateKey(current)) <= 0 &&
            !day.isBefore(cutoff) &&
            entry.key.compareTo(since) >= 0 &&
            steps is num &&
            steps > 0) {
          result[entry.key] = steps.toInt();
        }
      }
      final today = dateKey(current);
      if (snapshot['date'] == today &&
          entrySteps(snapshot['steps']) > (result[today] ?? 0)) {
        result[today] = entrySteps(snapshot['steps']);
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  static int entrySteps(Object? value) =>
      value is num && value > 0 ? value.toInt() : 0;

  static Future<Map<String, int>> pending(
    String accountId, {
    DateTime? now,
  }) async {
    final days = await read(accountId, now: now);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return Map.fromEntries(
      days.entries.where(
        (day) =>
            day.value >
            (prefs.getInt('stepsy_step_ack_${accountId}_${day.key}') ?? 0),
      ),
    );
  }

  static Future<void> acknowledge(
    String accountId,
    String day,
    int steps,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getString(_ownerKey) != accountId) return;
    final key = 'stepsy_step_ack_${accountId}_$day';
    if (steps > (prefs.getInt(key) ?? 0)) await prefs.setInt(key, steps);
  }
}
