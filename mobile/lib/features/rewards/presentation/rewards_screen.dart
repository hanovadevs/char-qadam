import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../guided_tour/tour_targets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/services/haptics_service.dart';
import '../../../core/services/store_location.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../core/widgets/cozy_scene.dart';
import '../../../data/models/offer_models.dart';
import '../../points/providers/points_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../providers/rewards_provider.dart';
import 'reward_card.dart';
import '../../companion/companion_buddy.dart';
import '../../companion/experience_provider.dart';
import '../reward_goal.dart';
import 'reward_fireworks.dart';
import 'voucher_filters.dart';

class RewardsScreen extends ConsumerStatefulWidget {
  final String? partnerId;
  const RewardsScreen({super.key, this.partnerId});
  @override
  ConsumerState<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends ConsumerState<RewardsScreen> {
  String _filter = 'all';
  String _search = '';
  final _searchController = TextEditingController();
  bool _browseBrands = false;
  VoucherSort _sort = VoucherSort.lowestPoints;
  VoucherFilters _voucherFilters = const VoucherFilters();
  String? _openedOffer;
  bool _redemptionIssue = false;
  int _redemptionEvent = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFilters(List<OfferModel> catalog) async {
    FocusScope.of(context).unfocus();
    final brands = <String, String>{};
    final categories = <String, String>{};
    for (final offer in catalog) {
      final brand = offer.partnerName?.trim();
      final category = offer.partnerCategory?.trim();
      if (brand != null && brand.isNotEmpty) brands[offer.partnerId] = brand;
      if (category != null && category.isNotEmpty) {
        categories[category.toLowerCase()] = category;
      }
    }
    final filters = await showModalBottomSheet<VoucherFilters>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => VoucherFilterSheet(
        initial: _voucherFilters,
        brands: brands,
        categories: categories,
      ),
    );
    if (mounted && filters != null) setState(() => _voucherFilters = filters);
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _search = '';
      _filter = 'all';
      _voucherFilters = const VoucherFilters();
    });
  }

  void _openBrand(OfferModel offer) {
    FocusScope.of(context).unfocus();
    context.push('/rewards/brand/${Uri.encodeComponent(offer.partnerId)}');
  }

  Future<void> _refreshAll() => Future.wait([
    ref.read(rewardsProvider.notifier).fetchOffers(),
    ref.read(pointsProvider.notifier).refresh(),
  ]);

  Future<void> _redeem(String offerId) async {
    setState(() {
      _redemptionIssue = false;
      _redemptionEvent++;
    });
    final notifier = ref.read(rewardsProvider.notifier);
    final result = await notifier.redeem(offerId);
    if (!mounted) return;
    if (result == null) {
      setState(() {
        _redemptionIssue = true;
        _redemptionEvent++;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(rewardsProvider).errorMessage ??
                'Could not get this reward. Please try again.',
          ),
        ),
      );
      return;
    }
    HapticsService.light();
    // Select active even when Wallet was previously left on Used or Expired.
    ref.read(walletProvider.notifier).fetchVouchers('active');
    final celebrate = !result.isReplay;
    if (celebrate) showRewardFireworks(context);
    context.go(
      Uri(
        path: '/wallet',
        queryParameters: {
          'highlight': result.voucherId,
          if (result.isReplay) 'recovered': 'true',
        },
      ).toString(),
    );
    await notifier.acknowledgePurchase(offerId, result.requestKey);
  }

  Future<void> _confirm(OfferModel offer, int balance) async {
    HapticsService.light();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CompanionBuddy(clip: 'gift', size: 76),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Make it yours.',
                      style: AppTheme.of(context).largeTitleStyle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(offer.title, style: AppTheme.of(context).headlineStyle),
              if (offer.partnerName != null)
                Text(
                  offer.partnerName!,
                  style: AppTheme.of(context).captionStyle,
                ),
              if (offer.minBasket != null && offer.minBasket! > 0)
                Text(
                  'Minimum spend Rs ${NumberFormat.decimalPattern().format(offer.minBasket)}',
                  style: AppTheme.of(context).bodyStyle,
                ),
              if (offer.endsAt != null)
                Text(
                  'Offer ends ${DateFormat('d MMM yyyy').format(offer.endsAt!.toLocal())}',
                  style: AppTheme.of(context).captionStyle,
                ),
              const SizedBox(height: 24),
              SurfaceCard(
                color: AppTheme.of(context).mintWash,
                child: Column(
                  children: [
                    _math('Your balance', balance),
                    const SizedBox(height: 12),
                    _math('This reward', -offer.pointsCost),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(),
                    ),
                    _math('After redemption', balance - offer.pointsCost),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'One per account. Your voucher will be saved in My rewards. Show its QR code at the store to use it.',
                style: AppTheme.of(context).captionStyle,
              ),
              const SizedBox(height: 24),
              const CompanionGuide(
                clip: 'point',
                message:
                    'Happy with the terms? Confirm below. I’ll meet you in Wallet.',
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(sheetContext, true),
                  child: const Text('Confirm & redeem'),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(sheetContext, false),
                  child: const Text('Not now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) await _redeem(offer.id);
  }

  Future<void> _details(OfferModel offer) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CompanionBuddy(size: 64, clip: 'point'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      offer.partnerName ?? 'Stepsy partner',
                      style: AppTheme.of(context).headlineStyle,
                    ),
                  ),
                ],
              ),
              Text(
                discountLabel(offer.discountType, offer.discountValue),
                style: AppTheme.of(context).largeTitleStyle,
              ),
              const SizedBox(height: 8),
              Text(offer.title, style: AppTheme.of(context).titleStyle),
              const SizedBox(height: 12),
              Text(
                '${offer.pointsCost} points · One per account',
                style: AppTheme.of(context).headlineStyle,
              ),
              if (offer.minBasket != null && offer.minBasket! > 0)
                Text(
                  'Minimum spend Rs ${NumberFormat.decimalPattern().format(offer.minBasket)}',
                  style: AppTheme.of(context).bodyStyle,
                ),
              if (offer.partnerLocation != null)
                Text(
                  offer.partnerLocation!,
                  style: AppTheme.of(context).bodyStyle,
                ),
              if (widget.partnerId == null && offer.partnerId.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openBrand(offer);
                  },
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text('Browse brand vouchers'),
                ),
              if (offer.endsAt != null)
                Text(
                  'Offer ends ${DateFormat('d MMM yyyy, h:mm a').format(offer.endsAt!.toLocal())}',
                  style: AppTheme.of(context).bodyStyle,
                ),
              const SizedBox(height: 12),
              Text(
                offer.description?.trim().isNotEmpty == true
                    ? offer.description!
                    : 'Show your issued voucher at the participating store. Check the branch and minimum spend before redeeming.',
                style: AppTheme.of(context).bodyStyle,
              ),
              const CompanionGuide(
                message:
                    'Check the branch and minimum spend. Your little treat should fit your plans.',
                clip: 'peek',
              ),
              const SizedBox(height: 16),
              if (eligibleReward(offer))
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await ref
                          .read(experienceProvider.notifier)
                          .update(rewardId: offer.id);
                      if (mounted && sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Walking goal saved on this phone. Stock and price are not reserved.',
                            ),
                          ),
                        );
                      }
                    } catch (_) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not save your walking goal. Please try again.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Make this my walking goal'),
                ),
              const SizedBox(height: 12),
              if (offer.alreadyRedeemed)
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    context.go('/wallet?offer=${offer.id}');
                  },
                  child: const Text('View voucher'),
                )
              else
                ElevatedButton(
                  onPressed:
                      !eligibleReward(offer) ||
                          (ref.read(pointsProvider).balanceData?.balance ??
                                  -1) <
                              offer.pointsCost
                      ? null
                      : () {
                          Navigator.pop(sheetContext);
                          _confirm(
                            offer,
                            ref.read(pointsProvider).balanceData!.balance,
                          );
                        },
                  child: Text('Redeem for ${offer.pointsCost} points'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _math(String label, int amount) => Row(
    children: [
      Expanded(child: Text(label, style: AppTheme.of(context).captionStyle)),
      Text(
        '${NumberFormat('#,###').format(amount)} pts',
        style: AppTheme.of(
          context,
        ).headlineStyle.copyWith(fontFeatures: AppTheme.tabular),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rewardsProvider);
    final balance = ref.watch(
      pointsProvider.select((value) => value.balanceData?.balance),
    );
    final partnerId = widget.partnerId;
    final brand = partnerId == null
        ? null
        : state.offers
              .where((offer) => offer.partnerId == partnerId)
              .firstOrNull;
    final query = _search.trim().toLowerCase();
    final terms = query.isEmpty
        ? const <String>[]
        : query.split(RegExp(r'\s+'));
    final now = DateTime.now();
    final catalog = state.offers
        .where((offer) => partnerId == null || offer.partnerId == partnerId)
        .toList();
    final hasFilters =
        terms.isNotEmpty || _filter != 'all' || _voucherFilters.count > 0;
    final offers = catalog.where((o) {
      if (!_voucherFilters.matches(o, now)) return false;
      if (terms.isNotEmpty) {
        final text =
            '${o.title} ${o.description ?? ''} ${o.partnerName ?? ''} '
                    '${o.partnerCategory ?? ''} ${o.partnerLocation ?? ''} '
                    '${voucherTypes[o.discountType] ?? ''} ${discountLabel(o.discountType, o.discountValue)}'
                .toLowerCase();
        if (!terms.every(text.contains)) return false;
      }
      return switch (_filter) {
        'ready' =>
          balance != null &&
              balance >= o.pointsCost &&
              eligibleReward(o, now: now),
        'available' => eligibleReward(o, now: now),
        'claimed' => o.alreadyRedeemed,
        _ => true,
      };
    }).toList()..sort(_sort.compare);
    final brands = <String, List<OfferModel>>{};
    if (_browseBrands) {
      for (final offer in offers) {
        brands.putIfAbsent(offer.partnerId, () => []).add(offer);
      }
    }
    final brandGroups = brands.values.toList();
    final candidates = offers.where((o) => eligibleReward(o, now: now));
    final affordable = candidates
        .where((o) => balance != null && o.pointsCost <= balance)
        .firstOrNull;
    final guided = affordable ?? candidates.firstOrNull;
    final requested = partnerId == null
        ? GoRouterState.of(context).uri.queryParameters['offer']
        : null;
    final requestKey = requested == null
        ? null
        : '$requested:${GoRouterState.of(context).uri.queryParameters['view']}';
    if (requestKey == null) _openedOffer = null;
    final target = requested == null
        ? null
        : state.offers.where((o) => o.id == requested).firstOrNull;
    if (target != null && requestKey != _openedOffer) {
      _openedOffer = requestKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _details(target);
      });
    }
    final header = <Widget>[
      if (partnerId == null)
        const CozyPageHeading(
          title: 'Rewards',
          subtitle: 'Find a voucher you’ll use.',
          pose: 'peek',
          compact: true,
        )
      else if (brand != null)
        _BrandHeader(offer: brand),
      if (partnerId != null && balance != null) ...[
        SurfaceCard(
          color: AppTheme.of(context).sageWash,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Semantics(
            label:
                'Points balance, ${NumberFormat.decimalPattern().format(balance)} points',
            excludeSemantics: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Points balance', style: AppTheme.of(context).bodyStyle),
                Text(
                  '${NumberFormat.decimalPattern().format(balance)} pts',
                  style: AppTheme.of(context).headlineStyle.copyWith(
                    color: AppTheme.of(context).accentDeep,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (partnerId == null)
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Vouchers')),
            ButtonSegment(value: true, label: Text('Brands')),
          ],
          selected: {_browseBrands},
          onSelectionChanged: (value) =>
              setState(() => _browseBrands = value.single),
        ),
      const SizedBox(height: 12),
      TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (value) => setState(() => _search = value),
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        decoration: InputDecoration(
          hintText: _browseBrands
              ? 'Search brands or vouchers'
              : 'Search vouchers',
          helperText: 'Find by brand, reward or area',
          prefixIcon: const Icon(CupertinoIcons.search),
          suffixIcon: _search.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _search = '');
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
      ),
      const SizedBox(height: 12),
      FilterPills(
        key: partnerId == null ? tourKey(ref, 'rewards.filters') : null,
        options: const {
          'all': 'Explore all',
          'ready': 'Within my points',
          'available': 'Available',
          'claimed': 'Claimed',
        },
        selected: _filter,
        onSelected: (value) => setState(() => _filter = value),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: () => _openFilters(catalog),
            icon: const Icon(Icons.tune_rounded),
            label: Text(
              _voucherFilters.count == 0
                  ? 'Filters'
                  : 'Filters (${_voucherFilters.count})',
            ),
          ),
          if (hasFilters)
            TextButton(
              onPressed: _clearFilters,
              child: const Text('Clear all'),
            ),
        ],
      ),
      if (state.isRedeeming)
        CompanionGuide(
          clip: 'gift',
          event: _redemptionEvent,
          message: 'Saving your voucher…',
        )
      else if (_redemptionIssue)
        CompanionGuide(
          clip: 'reassure',
          event: _redemptionEvent,
          message: 'Could not save your voucher. See details below.',
        )
      else if (guided != null && !_browseBrands && partnerId == null)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => _details(guided),
            child: Text(
              affordable != null ? 'Help me choose' : 'Find my next goal',
            ),
          ),
        ),
      const SizedBox(height: 20),
      if (state.errorMessage != null)
        StatusNotice(state.errorMessage!, onRetry: _refreshAll),
      if (_filter == 'ready' && balance == null)
        StatusNotice(
          'Your points balance is unavailable.',
          onRetry: _refreshAll,
        ),
      for (final entry in state.pendingPurchases.entries.where(
        (entry) =>
            partnerId == null ||
            state.offers.any(
              (offer) => offer.partnerId == partnerId && offer.id == entry.key,
            ),
      ))
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Let’s finish that reward.',
                  style: AppTheme.of(context).headlineStyle,
                ),
                const SizedBox(height: 8),
                Text(
                  'A previous purchase needs confirmation. Recover it safely without paying twice.',
                  style: AppTheme.of(context).captionStyle,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: state.isRedeeming
                      ? null
                      : () => _redeem(entry.key),
                  child: const Text('Recover purchase'),
                ),
              ],
            ),
          ),
        ),
      if (state.isLoading && state.offers.isEmpty)
        const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (offers.isEmpty)
        EmptyState(
          key: partnerId == null ? tourKey(ref, 'rewards.offer') : null,
          title: hasFilters && _filter != 'ready'
              ? 'No matches yet'
              : _filter == 'ready'
              ? 'Your next reward is ahead.'
              : 'No vouchers available',
          message: _filter == 'ready'
              ? 'Keep collecting points, or explore everything you can work towards.'
              : hasFilters
              ? 'Change your search or clear filters to see more vouchers.'
              : 'Partner offers will appear here when they’re available.',
          action: hasFilters ? 'Clear filters' : null,
          onAction: hasFilters ? _clearFilters : null,
        )
      else
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  _browseBrands
                      ? '${brands.length} ${brands.length == 1 ? 'brand' : 'brands'}'
                      : '${offers.length} ${offers.length == 1 ? 'voucher' : 'vouchers'}',
                  style: AppTheme.of(context).headlineStyle,
                ),
              ),
            ),
            if (!_browseBrands)
              PopupMenuButton<VoucherSort>(
                tooltip: 'Sort vouchers',
                initialValue: _sort,
                onSelected: (value) => setState(() => _sort = value),
                itemBuilder: (_) => [
                  for (final option in VoucherSort.values)
                    PopupMenuItem(value: option, child: Text(option.label)),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort_rounded),
                      SizedBox(width: 4),
                      Text('Sort'),
                    ],
                  ),
                ),
              ),
          ],
        ),
    ];
    return Scaffold(
      appBar: partnerId == null
          ? const CozyAppBar()
          : AppBar(title: Text(brand?.partnerName ?? 'Brand vouchers')),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView.builder(
          key: partnerId == null ? tourKey(ref, 'page.2') : null,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            partnerId == null ? tourBottomPadding(ref, context) : 24,
          ),
          itemCount:
              header.length +
              (_browseBrands ? brandGroups.length : offers.length),
          itemBuilder: (context, index) {
            if (index < header.length) return header[index];
            final item = index - header.length;
            final key = partnerId == null && item == 0
                ? tourKey(ref, 'rewards.offer')
                : null;
            if (_browseBrands) {
              final group = brandGroups[item];
              return Padding(
                key: key ?? ValueKey(group.first.partnerId),
                padding: const EdgeInsets.only(bottom: 10),
                child: SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(
                      Icons.storefront_outlined,
                      color: AppTheme.of(context).accentDeep,
                    ),
                    title: Text(group.first.partnerName ?? 'Stepsy partner'),
                    subtitle: Text(
                      '${group.length} ${group.length == 1 ? 'voucher' : 'vouchers'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openBrand(group.first),
                  ),
                ),
              );
            }
            final offer = offers[item];
            return RewardCard(
              key: key ?? ValueKey(offer.id),
              offer: offer,
              balance: balance,
              busy: state.isRedeeming,
              onRedeem: () => _confirm(offer, balance!),
              onDetails: () => _details(offer),
              onClaimed: () => context.go('/wallet?offer=${offer.id}'),
              onBrand: partnerId != null || offer.partnerId.isEmpty
                  ? null
                  : () => _openBrand(offer),
              showCover: partnerId == null,
            );
          },
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  final OfferModel offer;
  const _BrandHeader({required this.offer});

  @override
  Widget build(BuildContext context) {
    final location = storeLocationUri(
      mapsUrl: offer.partnerGoogleMapsUrl,
      name: offer.partnerName,
      address: offer.partnerLocation,
    );
    final cover = offer.partnerCoverImageUrl;
    final address = offer.partnerLocation;
    if (cover == null && location == null && (address?.isEmpty ?? true)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SurfaceCard(
        color: AppTheme.of(context).sageWash,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (cover != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 2.8,
                  child: Image.network(
                    cover,
                    cacheWidth: 768,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Center(child: Icon(Icons.storefront_outlined)),
                  ),
                ),
              ),
            if (address?.isNotEmpty == true)
              Padding(
                padding: EdgeInsets.only(top: cover == null ? 0 : 12),
                child: Text(address!, style: AppTheme.of(context).bodyStyle),
              ),
            if (location != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => openStoreLocation(context, location),
                  icon: const Icon(Icons.place_outlined),
                  label: const Text('Open in Google Maps'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
