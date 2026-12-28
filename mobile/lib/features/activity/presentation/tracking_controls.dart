import '../../../core/services/health_consent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../core/services/background_sync_service.dart';
import '../../../data/activity/health_service.dart';
import '../providers/activity_provider.dart';
import '../providers/tracking_controller.dart';

class TrackingControls extends ConsumerStatefulWidget {
  final bool compact;
  const TrackingControls({super.key, this.compact = false});
  @override
  ConsumerState<TrackingControls> createState() => _TrackingControlsState();
}

class _TrackingControlsState extends ConsumerState<TrackingControls>
    with WidgetsBindingObserver {
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(trackingControllerProvider.notifier).refresh();
    }
  }

  Future<void> _change(bool resume) async {
    setState(() => _busy = true);
    try {
      final control = ref.read(trackingControllerProvider.notifier);
      if (resume) {
        if (!await HealthConsent.request(context)) return;
        await ref.read(healthServiceProvider).requestPermissions();
        if (!await control.resume()) {
          throw StateError('Allow motion access to resume tracking.');
        }
        await BackgroundSyncService.initialize();
        await ref.read(activityProvider.notifier).initAndSync(force: true);
      } else {
        await control.pause();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not change tracking. Check motion permission and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openBatterySettings() async {
    try {
      await ref.read(trackingControllerProvider.notifier).batterySettings();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Open Android Settings → Apps → Stepsy → Battery and allow background activity.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(trackingControllerProvider);
    if (status == null) return const SizedBox.shrink();
    if (widget.compact) {
      final palette = AppTheme.of(context);
      final active = status.running && !status.paused;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: SurfaceCard(
          color: active ? palette.sageWash : palette.peachWash,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      active
                          ? Icons.directions_walk_rounded
                          : Icons.pause_rounded,
                      color: palette.accentDeep,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          status.paused
                              ? 'Tracking paused'
                              : active
                              ? 'Background tracking on'
                              : 'Tracking needs attention',
                          style: palette.headlineStyle,
                        ),
                        Text(
                          status.paused
                              ? 'Your saved progress stays here.'
                              : status.vehicleBlocked
                              ? 'Bike/car movement is excluded.'
                              : active
                              ? 'Your walks keep counting.'
                              : 'Resume to count your walks.',
                          style: palette.captionStyle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _change(!active),
                    icon: Icon(
                      active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(active ? 'Stop tracking' : 'Resume tracking'),
                  ),
                  if (active && !status.unrestricted)
                    TextButton.icon(
                      onPressed: _openBatterySettings,
                      icon: const Icon(Icons.battery_saver_rounded),
                      label: const Text('Allow background activity'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                status.paused
                    ? 'Tracking paused'
                    : status.running
                    ? 'Background tracking on'
                    : 'Tracking is not running',
                style: AppTheme.of(context).captionStyle,
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _change(status.paused || !status.running),
                child: Text(
                  status.paused || !status.running
                      ? 'Resume tracking'
                      : 'Stop tracking',
                ),
              ),
            ],
          ),
          if (!status.paused &&
              status.running &&
              (!widget.compact ||
                  status.vehicleBlocked ||
                  status.vehicleFilter == 'UNAVAILABLE'))
            Text(
              status.vehicleBlocked
                  ? 'Bike/car movement detected. These sensor steps are excluded.'
                  : status.vehicleFilter == 'UNAVAILABLE'
                  ? 'Bike/car detection is unavailable on this device.'
                  : 'Bike/car detection uses motion sensors, without GPS.',
              style: AppTheme.of(context).captionStyle,
            ),
          if (status.paused)
            Text(
              'Your saved progress stays here. Resume when you want to count again.',
              style: AppTheme.of(context).captionStyle,
            ),
          if (!status.paused && !status.unrestricted) ...[
            if (!widget.compact)
              Text(
                'Allow background activity so tracking can continue after idle. This can use more battery; Stop tracking is always available in the notification.',
                style: AppTheme.of(context).captionStyle,
              ),
            TextButton(
              onPressed: _openBatterySettings,
              child: const Text('Allow background activity'),
            ),
            if (!widget.compact)
              Text(
                'On Redmi, also allow Autostart and choose No restrictions in Stepsy’s battery settings.',
                style: AppTheme.of(context).captionStyle,
              ),
          ],
        ],
      ),
    );
  }
}
