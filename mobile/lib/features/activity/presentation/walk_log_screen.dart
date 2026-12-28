import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../data/activity/walk_log.dart';
import '../providers/walk_log_provider.dart';

class WalkLogScreen extends ConsumerStatefulWidget {
  const WalkLogScreen({super.key});

  @override
  ConsumerState<WalkLogScreen> createState() => _WalkLogScreenState();
}

class _WalkLogScreenState extends ConsumerState<WalkLogScreen> {
  Timer? _clock;
  int? _sensorSteps;
  bool _tracking = false;
  bool _sampling = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final walk = ref.read(walkLogProvider).valueOrNull?.active;
    if (_sampling || _busy || walk?.recording != true) return;
    _sampling = true;
    try {
      final sample = await ref.read(walkLogProvider.notifier).readSensor();
      if (!mounted ||
          _busy ||
          ref.read(walkLogProvider).valueOrNull?.active != walk) {
        return;
      }
      setState(() {
        _sensorSteps = sample.steps;
        _tracking = sample.tracking;
      });
    } catch (_) {
      if (mounted && !_busy) setState(() => _tracking = false);
    } finally {
      _sampling = false;
    }
  }

  Future<bool> _run(Future<void> Function(WalkLogController) action) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(ref.read(walkLogProvider.notifier));
      return mounted;
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'This walk could not be updated. Try again.',
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        unawaited(_refresh());
      }
    }
  }

  Future<bool> _confirm(String title, String label) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(label),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _finish() async {
    if (await _run((controller) => controller.finish()) && mounted) {
      final walk = ref.read(walkLogProvider).valueOrNull?.completed.firstOrNull;
      if (walk != null) await _showWalk(walk);
    }
  }

  Future<void> _showWalk(Walk walk) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => _WalkSummary(walk: walk),
  );

  @override
  Widget build(BuildContext context) {
    final log = ref.watch(walkLogProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Walks')),
      body: log.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: StatusNotice(
            'Your walk history could not be loaded.',
            onRetry: () => ref.read(walkLogProvider.notifier).reload(),
          ),
        ),
        data: (log) {
          final walk = log.active;
          final best = log.longestWalk;
          final steps = walk?.stepsAt(_sensorSteps ?? walk.baseline ?? 0) ?? 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              SurfaceCard(
                color: AppTheme.of(context).peachWash,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      walk == null
                          ? 'Record a walk'
                          : (walk.recording
                                ? 'Walk in progress'
                                : 'Walk paused'),
                      style: AppTheme.of(context).titleStyle,
                    ),
                    const SizedBox(height: 8),
                    if (walk == null)
                      const Text(
                        'Save time, steps and estimated distance on this phone.',
                      ),
                    if (walk != null) ...[
                      Text(
                        '${NumberFormat.decimalPattern().format(steps)} steps · ${_duration(walk.elapsedAt(DateTime.now()))}',
                      ),
                      if (walk.recording && !_tracking && _sensorSteps != null)
                        TextButton(
                          onPressed: () => context.push('/tracking-help'),
                          child: const Text(
                            'Phone tracking is stopped. Open tracking help',
                          ),
                        ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  (controller) => walk?.recording == true
                                      ? controller.pause()
                                      : controller.startOrResume(),
                                ),
                          icon: Icon(
                            walk?.recording == true
                                ? Icons.pause_rounded
                                : Icons.directions_walk_rounded,
                          ),
                          label: Text(
                            walk == null
                                ? 'Start walk'
                                : (walk.recording ? 'Pause' : 'Resume'),
                          ),
                        ),
                        if (walk != null) ...[
                          OutlinedButton(
                            onPressed: _busy ? null : _finish,
                            child: const Text('Finish'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () async {
                                    if (await _confirm(
                                          'Discard this recording?',
                                          'Discard',
                                        ) &&
                                        mounted) {
                                      await _run(
                                        (controller) => controller.discard(),
                                      );
                                    }
                                  },
                            child: const Text('Discard'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                StatusNotice(_error!),
                TextButton(
                  onPressed: () => context.push('/tracking-help'),
                  child: const Text('Tracking help'),
                ),
              ],
              const SizedBox(height: 16),
              _challenge(log),
              const SizedBox(height: 24),
              Text('Saved walks', style: AppTheme.of(context).titleStyle),
              if (best != null)
                Text(
                  'Personal best · ${NumberFormat.decimalPattern().format(best.steps)} steps in one walk',
                ),
              if (log.completed.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('Finished walks will appear here.'),
                ),
              for (final saved in log.completed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    DateFormat.yMMMd().add_jm().format(
                      saved.startedAt.toLocal(),
                    ),
                  ),
                  subtitle: Text(
                    '${NumberFormat.decimalPattern().format(saved.steps)} steps · ${_duration(saved.elapsed)}',
                  ),
                  onTap: () => _showWalk(saved),
                  trailing: IconButton(
                    tooltip: 'Delete saved walk',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _busy
                        ? null
                        : () async {
                            if (await _confirm(
                                  'Delete this saved walk?',
                                  'Delete',
                                ) &&
                                mounted) {
                              await _run(
                                (controller) => controller.delete(saved.id),
                              );
                            }
                          },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _challenge(WalkLog log) {
    final today = WalkLog.calendarDay(DateTime.now());
    final end = log.challengeEnd;
    final active = end != null && today.isBefore(end);
    final count = log.challengeWalkDays.length;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '7-day walking challenge',
            style: AppTheme.of(context).headlineStyle,
          ),
          const SizedBox(height: 6),
          const Text(
            'Save a walk of at least 100 steps on 5 different days in one week.',
          ),
          if (end != null) ...[
            const SizedBox(height: 10),
            Text(
              count >= WalkLog.challengeTarget
                  ? 'Challenge complete'
                  : '$count of ${WalkLog.challengeTarget} walking days',
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (count / WalkLog.challengeTarget)
                  .clamp(0.0, 1.0)
                  .toDouble(),
            ),
            if (active) ...[
              const SizedBox(height: 8),
              Text(
                'Ends ${DateFormat.MMMd().format(end.subtract(const Duration(days: 1)))}',
              ),
            ],
          ],
          if (!active)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run((controller) => controller.joinChallenge()),
              child: Text(
                end == null ? 'Join challenge' : 'Start a new challenge',
              ),
            ),
        ],
      ),
    );
  }
}

class _WalkSummary extends StatefulWidget {
  const _WalkSummary({required this.walk});
  final Walk walk;

  @override
  State<_WalkSummary> createState() => _WalkSummaryState();
}

class _WalkSummaryState extends State<_WalkSummary> {
  final _cardKey = GlobalKey();
  bool _sharing = false;

  Future<void> _share(BuildContext buttonContext) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    ui.Image? image;
    try {
      final box = buttonContext.findRenderObject()! as RenderBox;
      final anchor = box.localToGlobal(Offset.zero) & box.size;
      final card =
          _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      image = await card.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('The share card could not be created');
      if (!mounted) return;
      await Share.shareXFiles(
        [
          XFile.fromData(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            mimeType: 'image/png',
          ),
        ],
        fileNameOverrides: const ['stepsy-walk.png'],
        sharePositionOrigin: anchor,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Walk card could not be shared. Try again.'),
          ),
        );
      }
    } finally {
      image?.dispose();
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final walk = widget.walk;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepaintBoundary(
            key: _cardKey,
            child: ColoredBox(
              color: AppTheme.of(context).peachWash,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Stepsy walk',
                      style: AppTheme.of(context).titleStyle,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${NumberFormat.decimalPattern().format(walk.steps)} steps',
                      style: AppTheme.of(context).headlineStyle,
                    ),
                    Text(
                      '${_duration(walk.elapsed)} · ${walk.estimateKilometers.toStringAsFixed(2)} km estimated',
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) => FilledButton.icon(
              onPressed: _sharing ? null : () => _share(context),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Share walk card'),
            ),
          ),
        ],
      ),
    );
  }
}

String _duration(Duration value) {
  final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  return value.inHours == 0
      ? '$minutes:$seconds'
      : '${value.inHours}:$minutes:$seconds';
}
