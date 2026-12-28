import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/health_consent.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../data/activity/health_service.dart';
import '../../activity/presentation/daily_share_sheet.dart';

/// A usable local dashboard before creating an account. Never calls account APIs.
class GuestHomeScreen extends ConsumerStatefulWidget {
  const GuestHomeScreen({super.key});

  @override
  ConsumerState<GuestHomeScreen> createState() => _GuestHomeScreenState();
}

class _GuestHomeScreenState extends ConsumerState<GuestHomeScreen>
    with WidgetsBindingObserver {
  StreamSubscription<int>? _subscription;
  Timer? _timer;
  int _steps = 0;
  String _date = '';
  bool _enabled = false;
  bool _busy = false;
  String? _message;

  String get _today => DateFormat('yyyy-MM-dd').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscription = ref.read(healthServiceProvider).stepStream.listen(_record);
    _restore();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _restore());
  }

  void _record(int steps) {
    if (!mounted) return;
    setState(() {
      if (_date != _today) _steps = 0;
      _date = _today;
      _steps = max(_steps, steps);
    });
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final consent = await HealthConsent.hasConsent();
    if (!mounted) return;
    if (_date != _today) {
      setState(() {
        _date = _today;
        _steps = 0;
      });
    }
    if (!consent) return;
    try {
      final raw = prefs.getString(HealthService.nativeSnapshotKey);
      final snapshot = jsonDecode(raw ?? '{}') as Map<String, dynamic>;
      if (snapshot['date'] == _today) _record(snapshot['steps'] as int? ?? 0);
    } catch (_) {}
    if (mounted) setState(() => _enabled = consent);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _restore();
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!await HealthConsent.request(context, guest: true) || !mounted) {
        return;
      }
      final service = ref.read(healthServiceProvider);
      final permitted = await service.requestPermissions();
      if (!mounted) return;
      setState(() {
        _enabled = permitted;
        if (!permitted) {
          _message = 'Allow activity access in phone settings to count steps.';
        }
      });
      if (permitted) _record(await service.fetchTodaySteps());
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Tracking could not start. Check your phone permissions.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _account(String title, String reason) =>
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (sheetContext) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: AppTheme.of(context).titleStyle),
              const SizedBox(height: 12),
              Text(reason, style: AppTheme.of(context).bodyStyle),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.push('/register');
                },
                child: const Text('Create free account'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.push('/login');
                },
                child: const Text('I already have an account'),
              ),
            ],
          ),
        ),
      );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Stepsy'),
      actions: [
        IconButton(
          tooltip: 'Appearance',
          onPressed: () => showAppearanceSettings(context),
          icon: const Icon(Icons.brightness_6_outlined),
        ),
        TextButton(
          onPressed: () => context.push('/login'),
          child: const Text('Log in'),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'A little walk.\nA little win.',
            style: AppTheme.of(context).largeTitleStyle,
          ),
          const SizedBox(height: 8),
          Text(
            'Try step tracking. No account needed.',
            style: AppTheme.of(context).captionStyle,
          ),
          const SizedBox(height: 24),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Today', style: AppTheme.of(context).titleStyle),
                const SizedBox(height: 20),
                Center(
                  child: SizedBox(
                    width: 180,
                    height: 180,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: (_steps / 6000).clamp(0.0, 1.0),
                            strokeWidth: 10,
                            backgroundColor: AppTheme.of(context).hairline,
                            color: AppTheme.of(context).accentSolid,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.directions_walk_rounded,
                              color: AppTheme.of(context).accentSolid,
                              size: 30,
                            ),
                            Text(
                              NumberFormat.decimalPattern().format(_steps),
                              style: AppTheme.of(context).largeTitleStyle,
                            ),
                            Text(
                              'steps',
                              style: AppTheme.of(context).captionStyle,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  _enabled
                      ? 'Saved on this phone. Works offline.'
                      : 'Your first steps start here.',
                  textAlign: TextAlign.center,
                  style: AppTheme.of(context).captionStyle,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _start,
                  icon: const Icon(Icons.directions_walk_rounded),
                  label: Text(
                    _busy
                        ? 'Starting…'
                        : _enabled
                        ? 'Check tracking'
                        : 'Start counting',
                  ),
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _message!,
                      style: AppTheme.of(context).bodyStyle,
                    ),
                  ),
                TextButton(
                  onPressed: () => context.push('/tracking-help'),
                  child: const Text('Tracking help'),
                ),
                if (_steps > 0)
                  OutlinedButton.icon(
                    onPressed: () =>
                        showDailyShare(context, steps: _steps, goal: 6000),
                    icon: const Icon(Icons.ios_share_rounded),
                    label: const Text('Share progress'),
                  ),
              ],
            ),
          ),
          const SectionHeading('More with Stepsy'),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.stars_rounded),
                  title: const Text('Earn walking points'),
                  subtitle: const Text('Save eligible steps to your account.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _account(
                    'Save your walking points',
                    'Create an account to sync eligible steps and earn points.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.redeem_rounded),
                  title: const Text('Discover rewards'),
                  subtitle: const Text('Use points at participating partners.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _account(
                    'Find your next reward',
                    'Create an account to see available offers and redeem your points.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.people_outline_rounded),
                  title: const Text('Walk with friends'),
                  subtitle: const Text(
                    'Invite a friend and keep going together.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _account(
                    'Bring a friend along',
                    'Create an account to send invitations and join a shared challenge.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => context.push('/privacy'),
            child: const Text('Privacy & your data'),
          ),
        ],
      ),
    ),
  );
}
