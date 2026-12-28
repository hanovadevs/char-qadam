import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_theme.dart';

Future<void> showDailyShare(
  BuildContext context, {
  required int steps,
  required int goal,
  String? name,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _DailyShareSheet(
    steps: steps,
    goal: goal,
    name: name,
    date: DateTime.now(),
  ),
);

class _DailyShareSheet extends StatefulWidget {
  final int steps, goal;
  final String? name;
  final DateTime date;
  const _DailyShareSheet({
    required this.steps,
    required this.goal,
    required this.date,
    this.name,
  });
  @override
  State<_DailyShareSheet> createState() => _DailyShareSheetState();
}

class _DailyShareSheetState extends State<_DailyShareSheet> {
  final _card = GlobalKey();
  bool _forest = true, _includeName = false, _sharing = false;

  Future<void> _share(BuildContext buttonContext) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    ui.Image? image;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !buttonContext.mounted) return;
      final anchor = buttonContext.findRenderObject()! as RenderBox;
      final origin = anchor.localToGlobal(Offset.zero) & anchor.size;
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null || !mounted) return;
      await Share.shareXFiles(
        [
          XFile.fromData(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            mimeType: 'image/png',
          ),
        ],
        fileNameOverrides: [
          'stepsy-${DateFormat('yyyy-MM-dd').format(widget.date)}.png',
        ],
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not create your card. Please try again.'),
          ),
        );
      }
    } finally {
      image?.dispose();
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your walk. Your win.', style: palette.titleStyle),
          const SizedBox(height: 6),
          Text(
            'Share a card with today’s recorded steps.',
            style: palette.captionStyle,
          ),
          const SizedBox(height: 18),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: AspectRatio(
                aspectRatio: 320 / 410,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: RepaintBoundary(
                    key: _card,
                    child: MediaQuery.withNoTextScaling(
                      child: _AchievementCard(
                        steps: widget.steps,
                        goal: widget.goal,
                        date: widget.date,
                        forest: _forest,
                        name: _includeName ? widget.name : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Forest')),
              ButtonSegment(value: false, label: Text('Daylight')),
            ],
            selected: {_forest},
            onSelectionChanged: _sharing
                ? null
                : (value) => setState(() => _forest = value.single),
          ),
          if (widget.name?.trim().isNotEmpty == true)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include my name'),
              value: _includeName,
              onChanged: _sharing
                  ? null
                  : (value) => setState(() => _includeName = value),
            ),
          const SizedBox(height: 12),
          Builder(
            builder: (buttonContext) => FilledButton.icon(
              onPressed: _sharing ? null : () => _share(buttonContext),
              icon: const Icon(Icons.ios_share_rounded),
              label: Text(_sharing ? 'Creating card…' : 'Share card'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  final int steps, goal;
  final DateTime date;
  final bool forest;
  final String? name;
  const _AchievementCard({
    required this.steps,
    required this.goal,
    required this.date,
    required this.forest,
    this.name,
  });

  @override
  Widget build(BuildContext context) {
    final ink = forest ? const Color(0xFFF0F2E9) : AppTheme.accentDeep;
    final accent = forest ? const Color(0xFFB6D5A8) : AppTheme.accentSolid;
    final complete = goal > 0 && steps >= goal;
    final title = complete
        ? 'Daily goal reached.'
        : steps >= 10000
        ? 'Ten thousand strong.'
        : steps >= 5000
        ? 'Five thousand forward.'
        : steps >= 1000
        ? 'Small steps. Real progress.'
        : 'Every step counts.';
    return Container(
      width: 320,
      height: 410,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: forest ? const Color(0xFF1D3528) : const Color(0xFFF5F1DF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: AppTheme.bodyFont, color: ink),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.directions_walk_rounded, color: accent, size: 27),
                const SizedBox(width: 8),
                Text(
                  'Stepsy',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
                const Spacer(),
                Icon(
                  complete ? Icons.verified_rounded : Icons.route_rounded,
                  color: accent,
                  size: 28,
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              DateFormat('d MMMM yyyy').format(date),
              style: TextStyle(
                color: accent,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              title,
              style: TextStyle(
                fontSize: 27,
                height: 1.12,
                fontWeight: FontWeight.w900,
                color: ink,
              ),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                NumberFormat.decimalPattern().format(steps),
                style: TextStyle(
                  fontSize: 66,
                  height: 1,
                  letterSpacing: -2,
                  fontWeight: FontWeight.w900,
                  color: ink,
                ),
              ),
            ),
            Text(
              'steps today',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: goal > 0 ? (steps / goal).clamp(0, 1) : 0,
                minHeight: 7,
                color: accent,
                backgroundColor: accent.withValues(alpha: .2),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${NumberFormat.decimalPattern().format(goal)} step personal goal',
              style: TextStyle(fontSize: 12, color: accent),
            ),
            const Spacer(),
            if (name != null)
              Text(
                name!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              )
            else
              Text(
                'A little walk. A little win.',
                style: TextStyle(
                  color: ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
