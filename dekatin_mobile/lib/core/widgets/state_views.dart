import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

/// Centered loading state with an optional caption.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(WorkspaceTheme.gutterXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            if (message != null) ...[
              const SizedBox(height: WorkspaceTheme.gutterMd),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: WorkspaceTheme.bodyMedium(
                  color: WorkspaceTheme.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Friendly empty state with a warm icon tile and optional primary action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    super.key,
    this.description,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: WorkspaceTheme.gutterXl,
          vertical: compact ? WorkspaceTheme.gutterXl : 40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 72 : 84,
              height: compact ? 72 : 84,
              decoration: BoxDecoration(
                color: WorkspaceTheme.warmBand,
                shape: BoxShape.circle,
                border: Border.all(color: WorkspaceTheme.outlineVariant),
              ),
              child: Icon(
                icon,
                size: compact ? 32 : 38,
                color: WorkspaceTheme.primary,
              ),
            ),
            const SizedBox(height: WorkspaceTheme.gutterLg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: WorkspaceTheme.headlineMd(
                color: WorkspaceTheme.textPrimary,
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: WorkspaceTheme.gutterSm),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: WorkspaceTheme.bodyMedium(
                  color: WorkspaceTheme.textSecondary,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: WorkspaceTheme.gutterLg),
              FilledButton.icon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                icon: Icon(actionIcon ?? Icons.arrow_forward_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state with a retry affordance.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Belum bisa memuat data',
    this.description = 'Periksa koneksi internet lalu coba lagi.',
    this.onRetry,
  });

  final String title;
  final String description;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.wifi_off_rounded,
      title: title,
      description: description,
      actionLabel: onRetry == null ? null : 'Coba lagi',
      actionIcon: Icons.refresh_rounded,
      onAction: onRetry,
    );
  }
}

enum InfoBannerTone { info, success, warning, danger }

/// Inline message banner for status, success, and error feedback.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    required this.message,
    super.key,
    this.tone = InfoBannerTone.info,
    this.icon,
  });

  final String message;
  final InfoBannerTone tone;
  final IconData? icon;

  ({Color foreground, Color background, IconData icon}) get _style {
    return switch (tone) {
      InfoBannerTone.success => (
        foreground: WorkspaceTheme.onSuccessContainer,
        background: WorkspaceTheme.successContainer,
        icon: icon ?? Icons.check_circle_outline_rounded,
      ),
      InfoBannerTone.warning => (
        foreground: WorkspaceTheme.onWarningContainer,
        background: WorkspaceTheme.warningContainer,
        icon: icon ?? Icons.info_outline_rounded,
      ),
      InfoBannerTone.danger => (
        foreground: WorkspaceTheme.onDangerContainer,
        background: WorkspaceTheme.dangerContainer,
        icon: icon ?? Icons.error_outline_rounded,
      ),
      InfoBannerTone.info => (
        foreground: WorkspaceTheme.onSecondaryContainer,
        background: WorkspaceTheme.secondaryContainer,
        icon: icon ?? Icons.info_outline_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(style.icon, size: 18, color: style.foreground),
          const SizedBox(width: WorkspaceTheme.gutterSm),
          Expanded(
            child: Text(
              message,
              style: WorkspaceTheme.bodyMedium(color: style.foreground),
            ),
          ),
        ],
      ),
    );
  }
}
