import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../data/api/api_client.dart';
import '../../../data/auth/auth_state_provider.dart';
import '../providers/friend_requests_provider.dart';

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
      'Friends see your name or Walker label and challenge progress.';
  final _email = TextEditingController();
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _email.dispose();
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

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _status = 'Enter the email your friend uses for Stepsy.');
      return;
    }
    FocusScope.of(context).unfocus();
    await _action((client) async {
      await client.post('/friends/requests', data: {'email': email});
      if (!mounted) return;
      _email.clear();
      setState(
        () => _status =
            'Request submitted. Check the email if it doesn’t arrive.',
      );
    });
  }

  Future<void> _accept(FriendRequest request) => _action((client) async {
    try {
      await client.post('/friends/requests/${request.id}/accept');
      if (!mounted) return;
      ref.invalidate(_friends);
      setState(
        () => _status = 'Friend connected. See the challenge dates below.',
      );
    } finally {
      if (mounted) ref.invalidate(friendRequestsProvider);
    }
  });

  Future<void> _decline(FriendRequest request) => _action((client) async {
    await client.delete('/friends/requests/${request.id}');
    if (mounted) ref.invalidate(friendRequestsProvider);
  });

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_friends);
    final inbox = ref.watch(friendRequestsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Friends')),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait<void>([
            ref
                .refresh(_friends.future)
                .then<void>((_) {}, onError: (Object _) {}),
            ref
                .refresh(friendRequestsProvider.future)
                .then<void>((_) {}, onError: (Object _) {}),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (inbox.hasError)
              StatusNotice(
                'Could not load friend requests.',
                onRetry: () => ref.invalidate(friendRequestsProvider),
              ),
            if (inbox.valueOrNull?.isNotEmpty == true) ...[
              const SectionHeading('Friend requests'),
              Text(_sharingText, style: AppTheme.of(context).captionStyle),
              const SizedBox(height: 8),
              for (final request in inbox.valueOrNull!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          request.senderName,
                          style: AppTheme.of(context).headlineStyle,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            FilledButton(
                              onPressed: _busy ? null : () => _accept(request),
                              child: const Text('Accept'),
                            ),
                            TextButton(
                              onPressed: _busy ? null : () => _decline(request),
                              child: const Text('Decline'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Invite a friend',
                    style: AppTheme.of(context).titleStyle,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Use your friend’s Stepsy email. They’ll see your name or Walker label.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _email,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Friend’s Stepsy email',
                    ),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.send,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _send(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _send,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Send invite'),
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
        Text(friend.name, style: AppTheme.of(context).headlineStyle),
        Text(
          '${DateFormat.MMMd().format(friend.starts)} – ${DateFormat.MMMd().format(friend.ends)}',
        ),
        Text('You ${friend.myDays} days · Friend ${friend.friendDays} days'),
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
