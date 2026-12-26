import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';

enum StatusTone { neutral, success, warning, danger, accent, primary, info }

/// Compact status badge with a semantic dot or icon.
class StatusPill extends StatelessWidget {
  const StatusPill({
    required this.label,
    super.key,
    this.tone = StatusTone.neutral,
    this.icon,
    this.showDot = true,
    this.compact = false,
  });

  factory StatusPill.freshness(String status) {
    final isFresh = status == 'FRESH';
    return StatusPill(
      label: isFresh ? 'Live' : 'Perlu update',
      tone: isFresh ? StatusTone.success : StatusTone.warning,
    );
  }

  factory StatusPill.availability(String status) {
    return switch (status) {
      'ACTIVE' => const StatusPill(label: 'Aktif', tone: StatusTone.success),
      'PAUSED' => const StatusPill(label: 'Dijeda', tone: StatusTone.warning),
      'OFFLINE' => const StatusPill(label: 'Offline', tone: StatusTone.neutral),
      _ => StatusPill(label: status, tone: StatusTone.neutral),
    };
  }

  factory StatusPill.request(String status) {
    final tone = switch (status) {
      'ACCEPTED' || 'COMPLETED' => StatusTone.success,
      'PENDING' => StatusTone.warning,
      'REJECTED' || 'CANCELLED' || 'EXPIRED' => StatusTone.danger,
      _ => StatusTone.neutral,
    };
    return StatusPill(
      label: AppFormatters.requestStatusLabel(status),
      tone: tone,
    );
  }

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final bool showDot;
  final bool compact;

  ({Color foreground, Color background}) get _colors {
    return switch (tone) {
      StatusTone.success => (
        foreground: WorkspaceTheme.onSuccessContainer,
        background: WorkspaceTheme.successContainer,
      ),
      StatusTone.warning => (
        foreground: WorkspaceTheme.onWarningContainer,
        background: WorkspaceTheme.warningContainer,
      ),
      StatusTone.danger => (
        foreground: WorkspaceTheme.onDangerContainer,
        background: WorkspaceTheme.dangerContainer,
      ),
      StatusTone.accent => (
        foreground: WorkspaceTheme.onAccentContainer,
        background: WorkspaceTheme.accentContainer,
      ),
      StatusTone.primary => (
        foreground: WorkspaceTheme.onPrimaryContainer,
        background: WorkspaceTheme.primaryContainer,
      ),
      StatusTone.info => (
        foreground: WorkspaceTheme.onSecondaryContainer,
        background: WorkspaceTheme.secondaryContainer,
      ),
      StatusTone.neutral => (
        foreground: WorkspaceTheme.textSecondary,
        background: WorkspaceTheme.surfaceLow,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final textStyle = WorkspaceTheme.labelSmall(color: colors.foreground)
        .copyWith(fontSize: compact ? 10 : 11);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: colors.foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 12, color: colors.foreground),
            const SizedBox(width: 4),
          ],
          Text(label, style: textStyle),
        ],
      ),
    );
  }
}
