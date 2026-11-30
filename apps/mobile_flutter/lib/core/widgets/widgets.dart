import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';

/// Flat card with a warm hairline border. No shadows anywhere in the app.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.accent,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  /// Optional left accent strip (e.g. haldi for "today", mitti for "needs attention").
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: padding ?? const EdgeInsets.all(AsSpace.lg),
      child: child,
    );
    return Material(
      color: AsColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AsRadius.md),
        side: const BorderSide(color: AsColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: accent == null
            ? body
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4, color: accent),
                    Expanded(child: body),
                  ],
                ),
              ),
      ),
    );
  }
}

enum StepStatus { pending, done, unclear, skipped }

/// Status is always icon + word + colour, never colour alone.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.label});

  final StepStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon) = switch (status) {
      StepStatus.done => (
        AsColors.neem,
        AsColors.neemTint,
        Icons.check_circle_outline,
      ),
      StepStatus.unclear => (
        AsColors.mitti,
        AsColors.mittiTint,
        Icons.help_outline,
      ),
      StepStatus.pending => (AsColors.neel, AsColors.neelTint, Icons.schedule),
      StepStatus.skipped => (
        AsColors.inkSoft,
        AsColors.sunken,
        Icons.remove_circle_outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AsRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AsSpace.xl, bottom: AsSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small "DEMO" tag: every piece of sample data must carry it (PRD demo integrity).
class DemoBadge extends StatelessWidget {
  const DemoBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: AsColors.inkFaint),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(letterSpacing: 0.8),
      ),
    );
  }
}

/// The one decorative motif: a thin toran-like line of dots and small diamonds,
/// drawn in the border colour. Use at most once per screen, under a page title.
class ToranDivider extends StatelessWidget {
  const ToranDivider({super.key, this.color = AsColors.line});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 12,
      width: double.infinity,
      child: CustomPaint(painter: _ToranPainter(color)),
    );
  }
}

class _ToranPainter extends CustomPainter {
  _ToranPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 1;
    final fill = Paint()..color = color;
    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    const step = 28.0;
    for (var x = step / 2; x < size.width; x += step) {
      final i = (x / step).floor();
      if (i.isEven) {
        final d = Path()
          ..moveTo(x, y - 4)
          ..lineTo(x + 4, y)
          ..lineTo(x, y + 4)
          ..lineTo(x - 4, y)
          ..close();
        canvas.drawPath(d, fill);
      } else {
        canvas.drawCircle(Offset(x, y), 1.8, fill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ToranPainter old) => old.color != color;
}

/// Every write goes through this sheet: what will be saved, where it came from,
/// a big "yes" and a plain "no". Returns true only on an explicit yes.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required List<(String, String)> rows,
  required String source,
  required String yesLabel,
  required String noLabel,
}) async {
  final t = Theme.of(context).textTheme;
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AsColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AsRadius.md)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          AsSpace.xl,
          AsSpace.page,
          AsSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: t.headlineSmall),
            const SizedBox(height: AsSpace.xs),
            Text(source, style: t.bodySmall?.copyWith(color: AsColors.inkSoft)),
            const SizedBox(height: AsSpace.lg),
            // Long lists scroll; the yes/no buttons always stay visible.
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (label, value) in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AsSpace.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: t.labelMedium?.copyWith(
                                color: AsColors.inkSoft,
                              ),
                            ),
                            Text(value, style: t.titleMedium),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AsSpace.sm),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(yesLabel),
            ),
            const SizedBox(height: AsSpace.sm),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(noLabel),
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

/// Emergency guidance: sindoor tint, one sentence, a call-112 button.
/// Never dismissible on the screen where it appears.
class EmergencyBanner extends StatelessWidget {
  const EmergencyBanner({
    super.key,
    required this.message,
    required this.callLabel,
    required this.onCall,
  });

  final String message;
  final String callLabel;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AsSpace.lg),
        decoration: BoxDecoration(
          color: AsColors.sindoorTint,
          borderRadius: BorderRadius.circular(AsRadius.md),
          border: Border.all(color: AsColors.sindoor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.phone_in_talk, color: AsColors.sindoor),
                const SizedBox(width: AsSpace.sm),
                Expanded(
                  child: Text(
                    message,
                    style: t.titleMedium?.copyWith(color: AsColors.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AsSpace.md),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AsColors.sindoor),
              onPressed: onCall,
              icon: const Icon(Icons.call),
              label: Text(callLabel),
            ),
          ],
        ),
      ),
    );
  }
}
