import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_theme.dart';

/// Page side padding used across the app.
const double kGutter = 16;

/// Astryx Card: a flat surface with a hairline border.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;

  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.borderColor});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      side: BorderSide(color: borderColor ?? AppColors.line, width: borderColor == null ? 1 : 1.5),
    );
    return Material(
      color: AppColors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

enum Tone { neutral, brand, present, absent, open }

extension ToneColors on Tone {
  Color get fg => switch (this) {
        Tone.neutral => AppColors.brand,
        Tone.brand => AppColors.onInfoTint,
        Tone.present => AppColors.onPresentTint,
        Tone.absent => AppColors.onAbsentTint,
        Tone.open => AppColors.onOpenTint,
      };
  Color get bg => switch (this) {
        Tone.neutral => AppColors.neutralTint,
        Tone.brand => AppColors.infoTint,
        Tone.present => AppColors.presentTint,
        Tone.absent => AppColors.absentTint,
        Tone.open => AppColors.openTint,
      };
}

/// Astryx Badge: a small status pill. Always text, never colour alone.
class StatusTag extends StatelessWidget {
  final String label;
  final Tone tone;
  final IconData? icon;

  const StatusTag(this.label, {super.key, this.tone = Tone.neutral, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: tone.fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(label, style: AppText.small.copyWith(color: tone.fg, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.sectionLabel)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Empty, error and "nothing here yet" states share one layout.
class MessageView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: compact ? 24 : 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32, color: AppColors.inkFaint),
          const SizedBox(height: 12),
          Text(title, style: AppText.heading, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, style: AppText.bodyMuted, textAlign: TextAlign.center),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// The bottom tab bar: a rounded panel inset from the screen edges.
class AppBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;

  const AppBottomBar({super.key, required this.selectedIndex, required this.onSelected, required this.destinations});

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(AppTheme.pageRadius));
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: radius,
            border: Border.all(color: AppColors.line),
            boxShadow: AppTheme.floating,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: NavigationBar(
                height: 64,
                backgroundColor: AppColors.surface,
                selectedIndex: selectedIndex,
                onDestinationSelected: onSelected,
                destinations: destinations,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A panel whose children are rows separated by hairlines.
class ListPanel extends StatelessWidget {
  final List<Widget> children;
  final double dividerIndent;
  const ListPanel({super.key, required this.children, this.dividerIndent = 0});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(indent: dividerIndent),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One quiet bordered line for "nothing here" inside a section.
class InlineNote extends StatelessWidget {
  final String text;
  const InlineNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(text, style: AppText.bodyMuted),
    );
  }
}

/// Astryx Banner: the one notice for errors and warnings.
class Notice extends StatelessWidget {
  final String text;
  final Tone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  const Notice(this.text, {super.key, this.tone = Tone.absent, this.actionLabel, this.onAction});

  IconData get _icon => switch (tone) {
        Tone.absent => Icons.error_outline,
        Tone.open => Icons.warning_amber_rounded,
        Tone.present => Icons.check_circle_outline,
        _ => Icons.info_outline,
      };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(16, 12, actionLabel == null ? 16 : 4, 12),
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(AppTheme.radius)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_icon, size: 20, color: tone.fg),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: AppText.label.copyWith(color: tone.fg))),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: tone.fg,
                  minimumSize: const Size(48, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: AppText.label,
                ),
                child: Text(actionLabel!),
              ),
          ],
        ),
      ),
    );
  }
}

/// Astryx ProgressBar: an 8px rounded rail.
class AppProgress extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const AppProgress(this.value, {super.key, this.color = AppColors.brand, this.height = 8});

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        borderRadius: BorderRadius.circular(99),
        backgroundColor: AppColors.lineStrong,
        color: color,
      );
}

/// Astryx SegmentedControl: pick one of a few short options.
class AppSegmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const AppSegmented({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.sunken, borderRadius: BorderRadius.circular(AppTheme.controlRadius)),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: v == value,
                inMutuallyExclusiveGroup: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 125),
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: v == value ? AppColors.surface : AppColors.surface.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(AppTheme.innerRadius),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        color: v == value ? AppColors.ink : AppColors.inkMuted,
                        fontWeight: v == value ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Astryx Field: the label sits above its control.
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const LabeledField({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: AppText.label.copyWith(color: AppColors.ink))),
        const SizedBox(height: 4),
        Semantics(label: label, child: child),
      ],
    );
  }
}

/// Asks before doing something. True only when the person confirms.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      actionsOverflowButtonSpacing: 8,
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
        FilledButton(
          style: destructive ? AppTheme.destructive : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

// ── Loading placeholders ─────────────────────────────────────────────────────

/// A grey block standing in for text or a figure while content loads.
class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  const SkeletonBox({super.key, this.width = double.infinity, this.height = 12});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: AppColors.lineStrong, borderRadius: BorderRadius.circular(AppTheme.innerRadius)),
      );
}

/// Placeholder shaped like a page of time-stamped rows: a section heading and a list panel.
class ListSkeleton extends StatelessWidget {
  final int sections;
  final int rows;
  final bool leadingSummary;
  const ListSkeleton({super.key, this.sections = 2, this.rows = 3, this.leadingSummary = true});

  @override
  Widget build(BuildContext context) {
    Widget row() => const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 72, child: Align(alignment: Alignment.centerLeft, child: SkeletonBox(width: 52, height: 14))),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 180, height: 14),
                    SizedBox(height: 8),
                    SkeletonBox(width: 120, height: 11),
                  ],
                ),
              ),
            ],
          ),
        );

    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 24),
          children: [
            if (leadingSummary) ...[
              const Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [SkeletonBox(width: 90, height: 11), SizedBox(height: 10), SkeletonBox(width: 160, height: 18)],
                ),
              ),
            ],
            for (var s = 0; s < sections; s++) ...[
              const Padding(padding: EdgeInsets.fromLTRB(4, 24, 4, 10), child: SkeletonBox(width: 140, height: 12)),
              ListPanel(children: [for (var r = 0; r < rows; r++) row()]),
            ],
          ],
        ),
      ),
    );
  }
}

class Initials extends StatelessWidget {
  final String name;
  final double size;
  final Tone tone;
  const Initials(this.name, {super.key, this.size = 40, this.tone = Tone.neutral});

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty && !p.endsWith('.')).toList();
    final text = parts.isEmpty
        ? '?'
        : (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle),
      child: Text(
        text,
        style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w600, color: tone.fg),
      ),
    );
  }
}

/// A label/value pair used in detail rows.
class MetaRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const MetaRow(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.inkFaint),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: AppText.label, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

// ── Formatting ─────────────────────────────────────────────────────────────

class Fmt {
  Fmt._();

  static DateTime? parseDate(String? ymd) => ymd == null ? null : DateTime.tryParse(ymd);

  /// "Today", "Tomorrow", "Yesterday" or "Mon, 8 Dec".
  static String day(String? ymd) {
    final d = parseDate(ymd);
    if (d == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return DateFormat('EEE, d MMM').format(d);
  }

  static String longDay(String? ymd) {
    final d = parseDate(ymd);
    return d == null ? '' : DateFormat('EEEE, d MMMM').format(d);
  }

  /// "09:00" -> "9:00 AM"
  static String time(String? hhmm) {
    if (hhmm == null || !hhmm.contains(':')) return hhmm ?? '';
    final p = hhmm.split(':');
    final t = DateTime(2000, 1, 1, int.parse(p[0]), int.parse(p[1]));
    return DateFormat('h:mm a').format(t);
  }

  static String range(String? start, String? end) => '${time(start)} – ${time(end)}';

  static String clock(DateTime? t) => t == null ? '' : DateFormat('h:mm a').format(t.toLocal());

  static String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// "December 2026"
  static String month(String? ymd) {
    final d = parseDate(ymd);
    return d == null ? '' : DateFormat('MMMM y').format(d);
  }

  /// Section heading for a day: "Tomorrow · Wednesday, 9 December" or "Friday, 11 December".
  static String dayHeading(String ymd) {
    final rel = day(ymd);
    return (rel == 'Today' || rel == 'Tomorrow' || rel == 'Yesterday') ? '$rel · ${longDay(ymd)}' : longDay(ymd);
  }

  static DateTime? at(String ymd, String hhmm) {
    final d = parseDate(ymd);
    if (d == null || !hhmm.contains(':')) return null;
    final p = hhmm.split(':');
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    if (h == null || m == null) return null;
    return DateTime(d.year, d.month, d.day, h, m);
  }

  /// "in 25 min", "in 2 h 10 min"; null if the time has passed or is more than 12 hours away.
  static String? startsIn(String ymd, String hhmm, {DateTime? now}) {
    final t = at(ymd, hhmm);
    if (t == null) return null;
    final mins = t.difference(now ?? DateTime.now()).inMinutes;
    if (mins < 0 || mins > 12 * 60) return null;
    if (mins < 1) return 'now';
    if (mins < 60) return 'in $mins min';
    final h = mins ~/ 60, m = mins % 60;
    return m == 0 ? 'in $h h' : 'in $h h $m min';
  }

  /// True while the class is between its start and end time.
  static bool isHappening(String ymd, String start, String end, {DateTime? now}) {
    final s = at(ymd, start), e = at(ymd, end);
    if (s == null || e == null) return false;
    final n = now ?? DateTime.now();
    return !n.isBefore(s) && n.isBefore(e);
  }
}

String messageFrom(Object e) => e.toString().replaceAll('Exception: ', '');
