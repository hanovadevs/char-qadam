import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/stepsy_ui.dart';
import '../../../data/models/offer_models.dart';

enum VoucherSort {
  lowestPoints('Lowest points first'),
  highestPoints('Highest points first'),
  expiration('Ending soonest'),
  brand('Brand A–Z');

  const VoucherSort(this.label);
  final String label;

  int compare(OfferModel a, OfferModel b) {
    final primary = switch (this) {
      lowestPoints => a.pointsCost.compareTo(b.pointsCost),
      highestPoints => b.pointsCost.compareTo(a.pointsCost),
      expiration => _byEnd(a.endsAt, b.endsAt),
      brand => (a.partnerName ?? '').toLowerCase().compareTo(
        (b.partnerName ?? '').toLowerCase(),
      ),
    };
    if (primary != 0) return primary;
    final title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return title != 0 ? title : a.id.compareTo(b.id);
  }

  static int _byEnd(DateTime? a, DateTime? b) {
    if (a == null) return b == null ? 0 : 1;
    return b == null ? -1 : a.compareTo(b);
  }
}

const voucherTypes = {
  'PERCENT': 'Percentage off',
  'FIXED': 'Rupees off',
  'FREE_ITEM': 'Free item',
};

class VoucherFilters {
  const VoucherFilters({
    this.brand,
    this.category,
    this.discount,
    this.maxPoints,
    this.endingSoon = false,
    this.noMinimum = false,
  });

  final String? brand, category, discount;
  final int? maxPoints;
  final bool endingSoon, noMinimum;

  int get count => [
    brand != null,
    category != null,
    discount != null,
    maxPoints != null,
    endingSoon,
    noMinimum,
  ].where((active) => active).length;

  bool matches(OfferModel offer, DateTime now) =>
      (brand == null || offer.partnerId == brand) &&
      (category == null ||
          offer.partnerCategory?.trim().toLowerCase() == category) &&
      (discount == null || offer.discountType == discount) &&
      (maxPoints == null || offer.pointsCost <= maxPoints!) &&
      (!noMinimum || (offer.minBasket ?? 0) <= 0) &&
      (!endingSoon ||
          (offer.endsAt != null &&
              offer.endsAt!.isAfter(now) &&
              !offer.endsAt!.isAfter(now.add(const Duration(days: 7)))));
}

class VoucherFilterSheet extends StatefulWidget {
  const VoucherFilterSheet({
    super.key,
    required this.initial,
    required this.brands,
    required this.categories,
  });

  final VoucherFilters initial;
  final Map<String, String> brands, categories;

  @override
  State<VoucherFilterSheet> createState() => _VoucherFilterSheetState();
}

class _VoucherFilterSheetState extends State<VoucherFilterSheet> {
  late String? _brand = widget.initial.brand;
  late String? _category = widget.initial.category;
  late String? _discount = widget.initial.discount;
  late bool _endingSoon = widget.initial.endingSoon;
  late bool _noMinimum = widget.initial.noMinimum;
  late final _points = TextEditingController(
    text: widget.initial.maxPoints?.toString(),
  );

  @override
  void dispose() {
    _points.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _brand = _category = _discount = null;
    _endingSoon = _noMinimum = false;
    _points.clear();
  });

  Widget _choice(
    String label,
    String all,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> onChanged,
  ) {
    final items = options.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: ValueKey('voucher-filter-$label'),
          isExpanded: true,
          value: value != null && options.containsKey(value) ? value : '',
          onChanged: (choice) => onChanged(choice == '' ? null : choice),
          items: [
            DropdownMenuItem(value: '', child: Text(all)),
            for (final option in items)
              DropdownMenuItem(
                value: option.key,
                child: Text(option.value, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: motionDuration(context),
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Voucher filters', style: AppTheme.of(context).titleStyle),
                TextButton(
                  onPressed: _clear,
                  child: const Text('Reset filters'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.brands.length > 1) ...[
              _choice(
                'Brand',
                'Any brand',
                _brand,
                widget.brands,
                (value) => setState(() => _brand = value),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.categories.isNotEmpty) ...[
              _choice(
                'Category',
                'Any category',
                _category,
                widget.categories,
                (value) => setState(() => _category = value),
              ),
              const SizedBox(height: 12),
            ],
            _choice(
              'Discount type',
              'Any discount type',
              _discount,
              voucherTypes,
              (value) => setState(() => _discount = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _points,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: const InputDecoration(
                labelText: 'Maximum points',
                hintText: 'No limit',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ends within 7 days'),
              value: _endingSoon,
              onChanged: (value) => setState(() => _endingSoon = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('No minimum spend'),
              value: _noMinimum,
              onChanged: (value) => setState(() => _noMinimum = value),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                VoucherFilters(
                  brand: _brand,
                  category: _category,
                  discount: _discount,
                  maxPoints: int.tryParse(_points.text),
                  endingSoon: _endingSoon,
                  noMinimum: _noMinimum,
                ),
              ),
              child: const Text('Apply filters'),
            ),
          ],
        ),
      ),
    ),
  );
}
