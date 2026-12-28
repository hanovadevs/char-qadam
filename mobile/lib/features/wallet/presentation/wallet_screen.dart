import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../guided_tour/tour_targets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/services/haptics_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../core/widgets/cozy_scene.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../rewards/presentation/voucher_filters.dart';
import 'voucher_ticket.dart';
import '../../../data/models/voucher_models.dart';
import '../../companion/companion_buddy.dart';
import '../providers/wallet_provider.dart';

class WalletScreen extends ConsumerStatefulWidget {
  final String? highlightId;
  final String? offerId;
  final bool recovered;
  const WalletScreen({
    super.key,
    this.highlightId,
    this.offerId,
    this.recovered = false,
  });
  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  int _locateRequest = 0;
  final _search = TextEditingController();
  String? _discountType;
  bool _expiryFirst = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _locateHighlight();
    });
  }

  @override
  void didUpdateWidget(covariant WalletScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightId != widget.highlightId ||
        oldWidget.offerId != widget.offerId) {
      if (widget.highlightId != null || widget.offerId != null) {
        _search.clear();
        _discountType = null;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locateHighlight();
      });
    }
  }

  Future<void> _locateHighlight() async {
    final id = widget.highlightId;
    if (id == null && widget.offerId == null) return;
    final request = ++_locateRequest;
    // A recovered purchase might already have been used or expired.
    for (final status in ['active', 'redeemed', 'expired', 'cancelled']) {
      await ref.read(walletProvider.notifier).fetchVouchers(status);
      if (!mounted || request != _locateRequest) return;
      final state = ref.read(walletProvider);
      if (state.errorMessage != null ||
          state.vouchers.any(
            (v) => v.id == id || v.offerId == widget.offerId,
          )) {
        return;
      }
    }
    if (mounted && request == _locateRequest) {
      await ref.read(walletProvider.notifier).fetchVouchers('active');
    }
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    HapticsService.selection();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Voucher code copied')));
    }
  }

  Future<void> _share(VoucherModel voucher) async {
    try {
      await Share.share(
        '${voucher.offerTitle}\nStepsy voucher: ${voucher.shortCode}\nPresent at the partner store before ${DateFormat('d MMM yyyy').format(voucher.expiresAt.toLocal())}.',
      );
    } catch (_) {
      if (mounted) await _copy(voucher.shortCode);
    }
  }

  void _showQr(VoucherModel voucher) {
    HapticsService.light();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Your little win.',
                style: AppTheme.of(context).largeTitleStyle,
              ),
              const CompanionGuide(
                clip: 'point',
                message:
                    'At the store? Let the team scan this code or enter it below.',
              ),
              const SizedBox(height: 8),
              Text(
                voucher.offerTitle,
                style: AppTheme.of(context).headlineStyle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.of(context).surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.of(context).hairline),
                ),
                child: Semantics(
                  label:
                      'Voucher QR code. You can also give the store the code below.',
                  child: QrImageView(
                    data: voucher.shortCode,
                    version: QrVersions.auto,
                    size: 200,
                    backgroundColor: AppTheme.of(context).surface,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => _copy(voucher.shortCode),
                icon: const Icon(CupertinoIcons.doc_on_doc, size: 18),
                label: Text(
                  voucher.shortCode,
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontFeatures: AppTheme.tabular,
                    fontSize: 20,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Show this at checkout. The store confirms and uses your voucher once.',
                textAlign: TextAlign.center,
                style: AppTheme.of(context).captionStyle,
              ),
              const SizedBox(height: 8),
              Text(
                'Expires ${DateFormat('d MMM yyyy, h:mm a').format(voucher.expiresAt.toLocal())}',
                style: AppTheme.of(context).captionStyle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(walletProvider);
    final offersById = {
      for (final offer in ref.watch(rewardsProvider.select((s) => s.offers)))
        offer.id: offer,
    };
    final terms = _search.text
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .toList();
    final filtering = terms.isNotEmpty || _discountType != null;
    final vouchers =
        state.vouchers.where((voucher) {
          if (_discountType != null &&
              voucher.offerDiscountType != _discountType) {
            return false;
          }
          if (terms.isEmpty) return true;
          final offer = offersById[voucher.offerId];
          final text =
              '${voucher.offerTitle} ${voucher.shortCode} '
                      '${voucher.partnerName ?? offer?.partnerName ?? ''} '
                      '${voucher.partnerLocation ?? offer?.partnerLocation ?? ''} '
                      '${voucherTypes[voucher.offerDiscountType] ?? ''}'
                  .toLowerCase();
          return terms.every(text.contains);
        }).toList()..sort((a, b) {
          final aMatches =
              a.id == widget.highlightId || a.offerId == widget.offerId;
          final bMatches =
              b.id == widget.highlightId || b.offerId == widget.offerId;
          if (aMatches != bMatches) return aMatches ? -1 : 1;
          if (_expiryFirst) {
            final expiration = a.expiresAt.compareTo(b.expiresAt);
            if (expiration != 0) return expiration;
          }
          return b.issuedAt.compareTo(a.issuedAt);
        });
    final highlighted = vouchers.any((v) => v.id == widget.highlightId);
    final header = <Widget>[
      const CozyPageHeading(
        title: 'Wallet',
        subtitle: 'Your saved vouchers',
        pose: 'letter',
        compact: true,
      ),
      const SizedBox(height: 12),
      FilterPills(
        key: tourKey(ref, 'wallet.filters'),
        options: const {'active': 'Ready', 'history': 'History'},
        selected: state.selectedStatus == 'active' ? 'active' : 'history',
        onSelected: (status) {
          _locateRequest++;
          ref
              .read(walletProvider.notifier)
              .fetchVouchers(status == 'active' ? 'active' : 'redeemed');
        },
      ),
      if (state.selectedStatus != 'active') ...[
        const SizedBox(height: 8),
        FilterPills(
          options: const {
            'redeemed': 'Used',
            'expired': 'Expired',
            'cancelled': 'Cancelled',
          },
          selected: state.selectedStatus,
          onSelected: (status) {
            _locateRequest++;
            HapticsService.selection();
            ref.read(walletProvider.notifier).fetchVouchers(status);
          },
        ),
      ],
      if (state.vouchers.isNotEmpty || filtering) ...[
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          decoration: InputDecoration(
            labelText: 'Search saved vouchers',
            hintText: 'Voucher, brand or code',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear voucher search',
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            PopupMenuButton<String>(
              tooltip: 'Filter saved vouchers by discount',
              initialValue: _discountType ?? '',
              onSelected: (value) =>
                  setState(() => _discountType = value.isEmpty ? null : value),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: '',
                  child: Text('All discount types'),
                ),
                for (final type in voucherTypes.entries)
                  PopupMenuItem(value: type.key, child: Text(type.value)),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.of(context).surface,
                  border: Border.all(color: AppTheme.of(context).hairline),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: AppTheme.of(context).accentDeep,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      voucherTypes[_discountType] ?? 'Discount type',
                      style: AppTheme.of(context).captionStyle.copyWith(
                        color: AppTheme.of(context).inkPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.expand_more_rounded, size: 18),
                  ],
                ),
              ),
            ),
            FilterChip(
              label: const Text('Expiry first'),
              selected: _expiryFirst,
              onSelected: (value) => setState(() => _expiryFirst = value),
            ),
          ],
        ),
      ],
      const SizedBox(height: 20),
      if (highlighted)
        StatusNotice(
          widget.recovered
              ? 'Purchase recovered. No extra points spent.'
              : 'Reward unlocked. It’s right here.',
        ),
      if (highlighted && state.selectedStatus == 'active')
        const CompanionGuide(
          clip: 'point',
          message: 'At the store, tap Show voucher.',
        ),
      if (state.errorMessage != null)
        StatusNotice(
          state.errorMessage!,
          onRetry: () => ref.read(walletProvider.notifier).refresh(),
        ),
      if (state.isLoading && vouchers.isEmpty)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (!state.isLoading && vouchers.isEmpty && state.errorMessage == null)
        EmptyState(
          key: tourKey(ref, 'wallet.voucher'),
          title: filtering
              ? 'No matching vouchers'
              : state.selectedStatus == 'active'
              ? 'A space for your next win.'
              : 'Nothing here yet.',
          message: filtering
              ? 'Try another search or clear your filters.'
              : state.selectedStatus == 'active'
              ? 'Turn your points into something you’ll enjoy. Your vouchers will be waiting here.'
              : state.selectedStatus == 'redeemed'
              ? 'Rewards you use in store will appear here.'
              : state.selectedStatus == 'cancelled'
              ? 'Cancelled rewards stay here for your records.'
              : 'Expired rewards will appear here.',
          action: filtering ? 'Clear filters' : 'Explore rewards',
          onAction: filtering
              ? () => setState(() {
                  _search.clear();
                  _discountType = null;
                })
              : () => context.go('/rewards'),
        ),
    ];
    return Scaffold(
      appBar: const CozyAppBar(),
      body: RefreshIndicator(
        onRefresh: () => ref.read(walletProvider.notifier).refresh(),
        child: ListView.builder(
          key: tourKey(ref, 'page.3'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            tourBottomPadding(ref, context),
          ),
          itemCount: header.length + vouchers.length,
          itemBuilder: (context, index) {
            if (index < header.length) return header[index];
            final v = vouchers[index - header.length];
            return KeyedSubtree(
              key: index == header.length
                  ? tourKey(ref, 'wallet.voucher')
                  : ValueKey(v.id),
              child: VoucherTicket(
                key: ValueKey('voucher-${v.id}'),
                voucher: v,
                selected: v.id == widget.highlightId,
                offer: offersById[v.offerId],
                onShow: () => _showQr(v),
                onShare: () => _share(v),
              ),
            );
          },
        ),
      ),
    );
  }
}
