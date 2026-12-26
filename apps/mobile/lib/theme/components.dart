import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_theme.dart';

/// Page side padding used across the app.
const double kGutter = 16;

/// A flat white panel with a hairline border.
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
        Tone.neutral => AppColors.inkMuted,
        Tone.brand => AppColors.brand,
        Tone.present => AppColors.present,
        Tone.absent => AppColors.absent,
        Tone.open => AppColors.open,
      };
  Color get bg => switch (this) {
        Tone.neutral => AppColors.sunken,
        Tone.brand => AppColors.brandTint,
        Tone.present => AppColors.presentTint,
        Tone.absent => AppColors.absentTint,
        Tone.open => AppColors.openTint,
      };
}

/// Small status label. Always text, never colour alone.
class StatusTag extends StatelessWidget {
  final String label;
  final Tone tone;
  final IconData? icon;

  const StatusTag(this.label, {super.key, this.tone = Tone.neutral, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: tone.fg), const SizedBox(width: 4)],
          Text(label, style: AppText.small.copyWith(color: tone.fg, fontWeight: FontWeight.w600)),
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
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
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
}

String messageFrom(Object e) => e.toString().replaceAll('Exception: ', '');
