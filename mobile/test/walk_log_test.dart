import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qadam/data/activity/walk_log.dart';
import 'package:qadam/features/activity/presentation/walk_log_screen.dart';
import 'package:qadam/features/activity/providers/tracking_controller.dart';
import 'package:qadam/features/activity/providers/walk_log_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('finishing a walk opens its summary and keeps it in history', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var sensorSteps = 200;
    messenger.setMockMethodCallHandler(
      TrackingController.channel,
      (_) async =>
          jsonEncode({'walking_steps': sensorSteps, 'service_running': true}),
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(TrackingController.channel, null);
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          walkLogProvider.overrideWith(
            (_) =>
                WalkLogController(const WalkLogStorage('screen'), () => true),
          ),
        ],
        child: const MaterialApp(home: WalkLogScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start walk'));
    await tester.pumpAndSettle();
    sensorSteps += 150;
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('My Stepsy walk'), findsOneWidget);
    expect(find.text('150 steps'), findsOneWidget);
    expect(find.text('Share walk card'), findsOneWidget);
    Navigator.of(tester.element(find.text('My Stepsy walk'))).pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('150 steps ·'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  test('walk controls use motion deltas and preserve paused steps', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var counter = 100;
    var tracking = false;
    messenger.setMockMethodCallHandler(TrackingController.channel, (
      call,
    ) async {
      expect(call.method, 'snapshot');
      return jsonEncode({
        'steps': counter + 10000,
        'walking_steps': counter,
        'service_running': tracking,
      });
    });
    const storage = WalkLogStorage('controller');
    final controller = WalkLogController(storage, () => true);
    addTearDown(() {
      controller.dispose();
      messenger.setMockMethodCallHandler(TrackingController.channel, null);
      debugDefaultTargetPlatformOverride = null;
    });
    await controller.reload();
    await expectLater(controller.startOrResume(), throwsStateError);
    tracking = true;
    await controller.startOrResume();
    counter = 135;
    await controller.pause();
    counter = 300;
    await controller.startOrResume();
    counter = 333;
    await controller.finish();
    final saved = await storage.load();
    expect(saved.active, isNull);
    expect(saved.completed.single.steps, 68);
  });

  test(
    'restores a walk and counts only steps and time while recording',
    () async {
      const storage = WalkLogStorage('walker');
      final start = DateTime.utc(2026, 12, 28, 23, 55);
      final walk = Walk(
        id: 'first',
        startedAt: start,
        steps: 0,
        elapsed: Duration.zero,
      );
      await storage.save(WalkLog(active: walk.startSegment(start, 140)));

      final draft = (await storage.load()).active!;
      final paused = draft.stopSegment(
        start.add(const Duration(minutes: 10)),
        340,
      );
      final resume = start.add(const Duration(minutes: 15));
      final finish = start.add(const Duration(minutes: 20));
      final saved = paused
          .startSegment(resume, 440)
          .stopSegment(finish, 540, finish: true);
      expect(saved.steps, 300);
      expect(saved.elapsed, const Duration(minutes: 15));
      expect(saved.finishedAt, finish);
    },
  );

  test(
    'sign-out removes drafts, account deletion erases only that account',
    () async {
      const first = WalkLogStorage('first');
      const second = WalkLogStorage('second');
      final now = DateTime.utc(2026, 12, 28);
      final walk = Walk(
        id: 'walk',
        startedAt: now,
        steps: 150,
        elapsed: const Duration(minutes: 2),
      );
      final history = WalkLog(active: walk, completed: [walk]);
      await first.save(history);
      await second.save(history);
      await first.endAccountSession(deleteHistory: false);
      expect((await first.load()).active, isNull);
      expect((await first.load()).completed, hasLength(1));
      await first.endAccountSession(deleteHistory: true);
      expect((await first.load()).completed, isEmpty);
      expect((await second.load()).active?.id, 'walk');
    },
  );

  test(
    'challenge counts distinct qualifying calendar days inside its window',
    () {
      final start = DateTime(2026, 12, 28);
      Walk walk(int day, int steps) {
        final date = DateTime(start.year, start.month, start.day + day, 12);
        return Walk(
          id: '$day-$steps',
          startedAt: date,
          finishedAt: date,
          steps: steps,
          elapsed: Duration.zero,
        );
      }

      final log = WalkLog(
        challengeStart: WalkLog.calendarDay(start),
        completed: [
          walk(-1, 1000),
          walk(0, 150),
          walk(0, 300),
          walk(1, 99),
          walk(6, 200),
          walk(7, 1000),
        ],
      );
      expect(log.challengeWalkDays, {
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 3),
      });
      expect(log.delete('6-200').challengeWalkDays, hasLength(1));
      expect(log.longestWalk?.steps, 1000);
    },
  );
}
