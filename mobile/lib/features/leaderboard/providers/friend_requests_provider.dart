import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/api/api_client.dart';
import '../../../data/auth/auth_state_provider.dart';

class FriendRequest {
  const FriendRequest({required this.id, required this.senderName});

  final String id;
  final String senderName;

  factory FriendRequest.fromJson(Map<String, dynamic> json) => FriendRequest(
    id: json['id'] as String,
    senderName: json['sender_name'] as String,
  );
}

final friendRequestsProvider = FutureProvider.autoDispose<List<FriendRequest>>((
  ref,
) async {
  final userId = ref.watch(authStateProvider.select((state) => state.user?.id));
  if (userId == null) return const [];
  final response = await ref.watch(apiClientProvider).get('/friends/requests');
  return (response.data as List<dynamic>)
      .map((row) => FriendRequest.fromJson(row as Map<String, dynamic>))
      .toList();
});
