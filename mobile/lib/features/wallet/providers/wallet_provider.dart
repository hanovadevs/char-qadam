import '../../../core/services/user_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/voucher_models.dart';
import '../../../data/wallet/wallet_repository.dart';

class WalletState {
  final String selectedStatus; // active | redeemed | expired
  final List<VoucherModel> vouchers;
  final bool isLoading;
  final String? errorMessage;

  const WalletState({
    this.selectedStatus = 'active',
    this.vouchers = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  WalletState copyWith({
    String? selectedStatus,
    List<VoucherModel>? vouchers,
    bool? isLoading,
    String? errorMessage,
  }) {
    return WalletState(
      selectedStatus: selectedStatus ?? this.selectedStatus,
      vouchers: vouchers ?? this.vouchers,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

final walletProvider = StateNotifierProvider<WalletNotifier, WalletState>((
  ref,
) {
  final walletRepository = ref.watch(walletRepositoryProvider);
  return WalletNotifier(walletRepository: walletRepository);
});

class WalletNotifier extends StateNotifier<WalletState> {
  int _request = 0;
  final WalletRepository walletRepository;
  final _inFlight = <String, Future<List<VoucherModel>>>{};
  final _pages = <String, List<VoucherModel>>{};

  WalletNotifier({required this.walletRepository})
    : super(const WalletState()) {
    fetchVouchers(state.selectedStatus);
  }

  Future<void> fetchVouchers(String status) async {
    final request = ++_request;
    state = state.copyWith(
      selectedStatus: status,
      vouchers: status == state.selectedStatus
          ? state.vouchers
          : (_pages[status] ?? const []),
      isLoading: true,
      errorMessage: null,
    );
    try {
      if (!_pages.containsKey(status)) {
        try {
          final cached = await walletRepository.getCachedVouchers(status);
          if (!mounted || request != _request) return;
          if (cached != null) {
            _pages[status] = cached;
            state = state.copyWith(vouchers: cached);
          }
        } catch (_) {}
      }
      final future = _inFlight.putIfAbsent(
        status,
        () => walletRepository.getVouchers(status: status).whenComplete(() {
          _inFlight.remove(status);
        }),
      );
      final list = await future;
      _pages[status] = list;
      if (!mounted || request != _request) return;
      state = state.copyWith(vouchers: list, isLoading: false);
    } catch (e) {
      if (!mounted || request != _request) return;
      final msg = userError(e);
      state = state.copyWith(isLoading: false, errorMessage: msg);
    }
  }

  Future<void> refresh() async {
    await fetchVouchers(state.selectedStatus);
  }

  Future<void> refreshAfterMutation() async {
    final pending = _inFlight[state.selectedStatus];
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    if (mounted) await refresh();
  }
}
