import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../data/api/api_client.dart';
import '../../../data/auth/auth_state_provider.dart';

final _friends = FutureProvider.autoDispose((ref) async {
  final userId = ref.watch(authStateProvider.select((state) => state.user?.id));
  if (userId == null) return null;
  final response = await ref.watch(apiClientProvider).get('/friends');
  return _FriendsData(response.data as Map<String, dynamic>);
});

class _FriendsData {
  _FriendsData(Map<String, dynamic> json)
    : today = DateTime.parse(json['today'] as String),
      target = json['target_days'] as int,
      steps = json['qualifying_steps'] as int,
      friends = (json['friends'] as List<dynamic>)
          .map((row) => _Friend(row as Map<String, dynamic>))
          .toList();

  final DateTime today;
  final int target, steps;
  final List<_Friend> friends;
}

class _Friend {
  _Friend(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['display_name'] as String,
      starts = DateTime.parse(json['challenge_start'] as String),
      ends = DateTime.parse(json['challenge_end'] as String),
      myDays = json['my_days'] as int,
      friendDays = json['friend_days'] as int;

  final String id, name;
  final DateTime starts, ends;
  final int myDays, friendDays;
}

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  static const _sharingText =
      'Friends can see your Walker label and how many days you reach the step goal in a shared challenge. Removing a friend ends that access.';
  final _code = TextEditingController();
  bool _busy = false;
  String? _invite;
  String? _status;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _action(Future<void> Function(ApiClient client) action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action(ref.read(apiClientProvider));
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map<String, dynamic> ? body['detail'] : null;
      if (mounted) {
        setState(
          () => _status = message is String
              ? message
              : 'Could not connect. Try again.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _create() async {
    if (!await _confirm(
          'Create a friend invite?',
          '$_sharingText Invite codes can be used once within 24 hours. Creating a code replaces your previous unused code.',
          'Create invite',
        ) ||
        !mounted) {
      return;
    }
    await _action((client) async {
      final response = await client.post('/friends/invites');
      if (mounted) {
        setState(
          () => _invite =
              (response.data as Map<String, dynamic>)['code'] as String,
        );
      }
    });
  }

  Future<void> _accept() async {
    final code = _code.text.trim().toLowerCase();
    if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(code)) {
      setState(
        () => _status = 'Enter the 32-character code your friend shared.',
      );
      return;
    }
    if (!await _confirm('Accept this invite?', _sharingText, 'Accept invite') ||
        !mounted) {
      return;
    }
    await _action((client) async {
      await client.post('/friends/accept', data: {'code': code});
      if (!mounted) return;
      _code.clear();
      ref.invalidate(_friends);
      setState(
        () => _status = 'Friend connected. See the challenge dates below.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_friends);
    final invite = _invite;
    return Scaffold(
      appBar: AppBar(title: const Text('Friends')),
      body: RefreshIndicator(
        onRefresh: () => ref
            .refresh(_friends.future)
            .then<void>((_) {}, onError: (Object _) {}),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Walk with a friend', style: AppTheme.titleStyle),
                  const SizedBox(height: 8),
                  const Text(
                    'Create a one-use invite or enter a code a friend sent you.',
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: _busy ? null : _create,
                        child: const Text('Create invite'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _action((client) async {
                                await client.delete('/friends/invites/current');
                                if (mounted) {
                                  setState(() {
                                    _invite = null;
                                    _status = 'Unused invite revoked.';
                                  });
                                }
                              }),
                        child: const Text('Revoke unused invite'),
                      ),
                    ],
                  ),
                  if (invite != null) ...[
                    SelectableText(invite),
                    Builder(
                      builder: (context) => OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _action((_) async {
                                final box =
                                    context.findRenderObject()! as RenderBox;
                                await Share.share(
                            'Join me in a Stepsy walking challenge. In Stepsy, open Friends and enter this code.\n$invite',
                                  sharePositionOrigin:
                                      box.localToGlobal(Offset.zero) & box.size,
                                );
                              }),
                        icon: const Icon(Icons.ios_share_rounded),
                        label: const Text('Share invite'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    decoration: const InputDecoration(
                      labelText: 'Friend invite code',
                    ),
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _accept(),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _accept,
                    child: const Text('Accept invite'),
                  ),
                ],
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: StatusNotice(_status!)),
            ],
            const SectionHeading('Friend challenges'),
            data.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => StatusNotice(
                'Could not load your friends.',
                onRetry: () => ref.invalidate(_friends),
              ),
              data: (data) => data == null || data.friends.isEmpty
                  ? const Text(
                      'Your friends appear here when an invite is accepted.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Reach ${NumberFormat.decimalPattern().format(data.steps)} synced steps on ${data.target} different days. Challenge dates use Pakistan time.',
                        ),
                        const SizedBox(height: 12),
                        for (final friend in data.friends) ...[
                          _challenge(friend, data),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _challenge(_Friend friend, _FriendsData data) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(friend.name, style: AppTheme.headlineStyle),
        Text(
          '${DateFormat.MMMd().format(friend.starts)} – ${DateFormat.MMMd().format(friend.ends)}',
        ),
        Text(
          'You ${friend.myDays} days · Friend ${friend.friendDays} days',
        ),
        Wrap(
          spacing: 8,
          children: [
            if (data.today.isAfter(friend.ends))
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _action((client) async {
                        await client.post('/friends/${friend.id}/challenge');
                        if (mounted) ref.invalidate(_friends);
                      }),
                child: const Text('Start another challenge'),
              ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      if (!await _confirm(
                            'Remove ${friend.name}?',
                            'This ends your shared challenge and hides it from both accounts.',
                            'Remove',
                          ) ||
                          !mounted) {
                        return;
                      }
                      await _action((client) async {
                        await client.delete('/friends/${friend.id}');
                        if (mounted) ref.invalidate(_friends);
                      });
                    },
              child: const Text('Remove friend'),
            ),
          ],
        ),
      ],
    ),
  );
}
