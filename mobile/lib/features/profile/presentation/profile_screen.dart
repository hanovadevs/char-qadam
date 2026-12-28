import '../../../core/services/health_consent.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../guided_tour/tour_provider.dart';
import '../../guided_tour/tour_targets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/services/haptics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/services/user_error.dart';
import '../../../core/widgets/cozy_scene.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../companion/experience_provider.dart';
import '../../activity/providers/activity_provider.dart';
import '../../companion/experience_sheet.dart';
import '../../../data/activity/health_service.dart';
import '../../../data/auth/auth_state_provider.dart';
import '../../auth/presentation/sign_out_confirmation.dart';
import '../../../data/profile/profile_repository.dart';
import '../../leaderboard/providers/friend_requests_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isUpdating = false;

  void _editName() {
    final auth = ref.read(authStateProvider);
    final user = auth.user;
    if (user == null) return;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EditNameSheet(
        userId: user.id,
        initialName: user.displayName ?? auth.googleName ?? '',
      ),
    );
  }

  void _showEditProfileBottomSheet(BuildContext context) {
    final user = ref.read(authStateProvider).user;
    final countryController = TextEditingController(
      text: user?.country ?? 'PK',
    );
    final timezoneController = TextEditingController(
      text: user?.timezone ?? 'Asia/Karachi',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLg),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.of(context).hairline,
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Edit preferences',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.of(context).inkPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Country code (ISO-2)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.of(context).inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: countryController,
                decoration: const InputDecoration(
                  hintText: 'Two-letter country code',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Timezone',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.of(context).inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: timezoneController,
                decoration: const InputDecoration(hintText: 'Your timezone'),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusMd,
                          ),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        final messenger = ScaffoldMessenger.of(context);
                        setState(() => _isUpdating = true);
                        try {
                          final repo = ref.read(profileRepositoryProvider);
                          await repo.updateProfile(
                            country: countryController.text
                                .trim()
                                .toUpperCase(),
                            timezone: timezoneController.text.trim(),
                          );
                          await ref
                              .read(authStateProvider.notifier)
                              .refreshProfile();
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Preferences updated successfully'),
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(content: Text(userError(e))),
                          );
                        } finally {
                          if (mounted) setState(() => _isUpdating = false);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusMd,
                          ),
                        ),
                      ),
                      child: const Text('Save changes'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLg),
        ),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.of(context).hairline,
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Delete account',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.of(context).destructive,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This permanently deletes your profile, synced step history and support conversations. Active vouchers are cancelled and you will be signed out. De-identified reward transactions and device records remain for accounting and duplicate-reward prevention. This cannot be undone.',
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.of(context).inkSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      ),
                    ),
                    child: const Text('Keep account'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.of(context).destructive,
                      foregroundColor: AppTheme.of(context).surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      ),
                    ),
                    onPressed: () async {
                      Navigator.pop(context);
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _isUpdating = true);
                      try {
                        final repo = ref.read(profileRepositoryProvider);
                        await repo.deleteAccount();
                        await ref
                            .read(authStateProvider.notifier)
                            .logoutAfterAccountDeletion();
                      } catch (e) {
                        messenger.showSnackBar(
                          SnackBar(content: Text(userError(e))),
                        );
                      } finally {
                        if (mounted) setState(() => _isUpdating = false);
                      }
                    },
                    child: const Text('Delete account'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final user = auth.user;
    final goal = ref.watch(experienceProvider).goal;
    final connected = ref.watch(
      activityProvider.select((state) => state.hasPermission),
    );
    return Scaffold(
      appBar: const CozyAppBar(showPoints: false),
      body: ListView(
        key: tourKey(ref, 'page.4'),
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          tourBottomPadding(ref, context),
        ),
        children: [
          const CozyPageHeading(
            title: 'You',
            subtitle: 'Profile and settings',
            pose: 'wave',
            compact: true,
          ),
          const SizedBox(height: 10),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildAvatar(
                  auth.googlePhotoUrl,
                  user?.displayName ?? auth.googleName,
                  user?.email,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ??
                            (auth.googleName?.isNotEmpty == true
                                ? auth.googleName!
                                : 'Stepsy member'),
                        style: AppTheme.of(context).headlineStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Walking member',
                        style: AppTheme.of(context).captionStyle,
                      ),
                      if (user != null)
                        TextButton(
                          onPressed: _editName,
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          child: const Text('Edit profile'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_isUpdating) const LinearProgressIndicator(),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildSettingRow(
                  icon: CupertinoIcons.flag,
                  key: tourKey(ref, 'you.goal'),
                  title: 'Daily goal & companion',
                  trailing: NumberFormat.decimalPattern().format(goal),
                  onTap: () => showExperienceSettings(context),
                ),
                const Divider(),
                if (user?.leaderboardVisible != null) ...[
                  _buildSettingRow(
                    icon: CupertinoIcons.person_2,
                    title: 'Friends',
                    trailing: switch (ref
                            .watch(friendRequestsProvider)
                            .valueOrNull
                            ?.length ??
                        0) {
                      0 => null,
                      1 => '1 request',
                      final count => '$count requests',
                    },
                    onTap: () => context.push('/friends'),
                  ),
                  const Divider(),
                ],
                _buildSettingRow(
                  icon: CupertinoIcons.chart_bar,
                  title: 'Progress & activity',
                  onTap: () => context.push('/progress'),
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.link,
                  title: 'Activity connection',
                  trailing: connected ? 'Connected' : 'Connect',
                  onTap: () async {
                    HapticsService.light();
                    if (!await HealthConsent.request(context)) return;
                    await ref.read(healthServiceProvider).requestPermissions();
                    if (context.mounted) {
                      showModalBottomSheet<void>(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        builder: (ctx) => SafeArea(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Motion & fitness access',
                                  style: AppTheme.of(context).titleStyle,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Allow physical activity, notifications and background activity so Stepsy can count your walks. You can stop tracking from its notification and resume in Steps.',
                                  style: AppTheme.of(context).bodyStyle,
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton(
                                  onPressed: () {
                                    openAppSettings();
                                    Navigator.pop(ctx);
                                  },
                                  child: const Text('Open device settings'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                  },
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.slider_horizontal_3,
                  title: 'Preferences',
                  onTap: () => _showEditProfileBottomSheet(context),
                ),
                const Divider(),
                _buildSettingRow(
                  icon: Icons.palette_outlined,
                  title: 'Appearance',
                  trailing: switch (ref.watch(themeModeProvider)) {
                    ThemeMode.system => 'System',
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                  },
                  onTap: () => showAppearanceSettings(context),
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.bell,
                  key: tourKey(ref, 'you.notifications'),
                  title: 'Notifications & reminders',
                  onTap: () => context.push('/notifications'),
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.lock_shield,
                  title: 'Privacy & your data',
                  onTap: () => context.push('/privacy'),
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.shield,
                  key: tourKey(ref, 'you.privacy'),
                  title: 'Help, FAQs & support',
                  onTap: () => context.push('/support'),
                ),
                const Divider(),
                _buildSettingRow(
                  key: tourKey(ref, 'you.tour'),
                  icon: CupertinoIcons.sparkles,
                  title: 'Replay guided tour',
                  onTap: () {
                    context.go('/steps');
                    ref.read(guidedTourProvider.notifier).start();
                  },
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.doc_text,
                  title: 'Account details',
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    builder: (context) => SafeArea(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Account details',
                              style: AppTheme.of(context).titleStyle,
                            ),
                            const SizedBox(height: 16),
                            SelectableText(
                              user?.email ?? 'Email unavailable',
                              style: AppTheme.of(context).bodyStyle,
                            ),
                            const SizedBox(height: 16),
                            _buildDetailRow('Country', user?.country ?? 'PK'),
                            const SizedBox(height: 12),
                            _buildDetailRow(
                              'Timezone',
                              user?.timezone ?? 'Asia/Karachi',
                            ),
                            const SizedBox(height: 12),
                            _buildDetailRow(
                              'Member since',
                              user == null
                                  ? '—'
                                  : DateFormat(
                                      'MMMM yyyy',
                                    ).format(user.createdAt.toLocal()),
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Done'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildSettingRow(
                  icon: CupertinoIcons.square_arrow_right,
                  title: 'Sign out',
                  onTap: () => confirmSignOut(context, ref),
                ),
                const Divider(),
                _buildSettingRow(
                  icon: CupertinoIcons.trash,
                  title: 'Delete account',
                  titleColor: AppTheme.of(context).destructive,
                  iconColor: AppTheme.of(context).destructive,
                  onTap: () => _confirmDeleteAccount(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Image.asset(
              'assets/icon/Stepsy_Icon_sage.png',
              width: 28,
              height: 28,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Stepsy · By Hanova Devs',
            style: AppTheme.of(context).captionStyle,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingRow({
    Key? key,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? trailing,
    Color? titleColor,
    Color? iconColor,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: iconColor ?? AppTheme.of(context).inkSecondary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  color: titleColor ?? AppTheme.of(context).inkPrimary,
                ),
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(trailing, style: AppTheme.of(context).captionStyle),
              ),
            Icon(
              CupertinoIcons.chevron_forward,
              size: 14,
              color: AppTheme.of(context).inkTertiary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar(String? photoUrl, String? name, String? email) {
    const double size = 48;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;
    final seed = (name != null && name.isNotEmpty)
        ? name
        : (email != null && email.isNotEmpty ? email : '?');
    final initial = seed.characters.first.toUpperCase();

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.of(context).sageWash,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.of(context).hairline, width: 1),
        image: hasPhoto
            ? DecorationImage(image: NetworkImage(photoUrl), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: hasPhoto
          ? null
          : Text(
              initial,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.of(context).inkPrimary,
              ),
            ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 16,
      runSpacing: 6,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.of(context).inkSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppTheme.of(context).inkPrimary,
            letterSpacing: -0.1,
          ),
        ),
      ],
    );
  }
}

class _EditNameSheet extends ConsumerStatefulWidget {
  const _EditNameSheet({required this.userId, required this.initialName});

  final String userId;
  final String initialName;

  @override
  ConsumerState<_EditNameSheet> createState() => _EditNameSheetState();
}

class _EditNameSheetState extends ConsumerState<_EditNameSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final name = _name.text.trim();
    final auth = ref.read(authStateProvider.notifier);
    final repository = ref.read(profileRepositoryProvider);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await repository.updateProfile(displayName: name);
      if (updated.id != widget.userId || updated.displayName != name) {
        throw StateError('Profile update was not confirmed');
      }
      if (!mounted) return;
      await auth.rememberDisplayName(updated.id, name);
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save your display name. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        4,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Edit profile', style: AppTheme.of(context).titleStyle),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Display name'),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.isEmpty) return 'Enter a display name';
                if (name.runes.length > 50) return 'Use 50 characters or fewer';
                if (RegExp(
                  r'[\x00-\x1F\x7F-\x9F\u2028\u2029]',
                ).hasMatch(name)) {
                  return 'Keep your display name on one line';
                }
                return null;
              },
              onFieldSubmitted: (_) => _save(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              StatusNotice(_error!),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save display name'),
            ),
          ],
        ),
      ),
    ),
  );
}
