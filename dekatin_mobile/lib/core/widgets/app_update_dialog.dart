import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/update/app_update_models.dart';

/// Monochrome architectural + electric-lime modal dialog informing users of an
/// optional or mandatory Dekat.in application update.
class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({
    super.key,
    required this.currentVersion,
    required this.info,
    required this.isForced,
    this.onDismiss,
    this.onLaunchUrl,
    this.resolveUrl,
  });

  final String currentVersion;
  final AppUpdateInfo info;
  final bool isForced;
  final VoidCallback? onDismiss;
  final Future<void> Function(String url)? onLaunchUrl;
  final String Function(String url)? resolveUrl;

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  String? _feedback;
  bool _launching = false;

  Future<void> _handleUpdateTap() async {
    if (_launching) return;
    final platform = Theme.of(context).platform;
    final rawUrl = widget.info.downloadUrlForTargetPlatform(platform);
    final resolver = widget.resolveUrl;
    final targetUrl = (rawUrl.isNotEmpty && resolver != null)
        ? resolver(rawUrl)
        : rawUrl;

    if (targetUrl.isEmpty) {
      setState(() {
        _feedback =
            'Tautan pembaruan belum tersedia. Silakan cek kembali beberapa saat lagi.';
      });
      return;
    }

    setState(() {
      _launching = true;
      _feedback = null;
    });

    try {
      final launcher = widget.onLaunchUrl;
      if (launcher != null) {
        await launcher(targetUrl);
      } else {
        final uri = Uri.tryParse(targetUrl);
        if (uri == null ||
            !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          await Clipboard.setData(ClipboardData(text: targetUrl));
          if (mounted) {
            setState(() {
              _feedback =
                  'Tidak dapat membuka browser. Tautan update sudah disalin ke clipboard.';
            });
          }
        }
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: targetUrl));
      if (mounted) {
        setState(() {
          _feedback =
              'Gagal membuka tautan. Alamat update sudah disalin ke clipboard.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _launching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isForced = widget.isForced;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;

    return PopScope(
      canPop: !isForced,
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 360, maxHeight: maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: WorkspaceTheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: WorkspaceTheme.outlineVariant),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 32,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Obsidian circle with electric-lime glowing ring.
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: WorkspaceTheme.lime.withValues(alpha: 0.22),
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: WorkspaceTheme.primary,
                              border: Border.all(
                                color: isForced
                                    ? WorkspaceTheme.warning
                                    : WorkspaceTheme.lime,
                                width: 2.2,
                              ),
                            ),
                            child: Icon(
                              Icons.system_update_rounded,
                              size: 26,
                              color: isForced
                                  ? WorkspaceTheme.warningContainer
                                  : WorkspaceTheme.lime,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Status badge pill.
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isForced
                                ? WorkspaceTheme.dangerContainer
                                : WorkspaceTheme.limeSoft,
                            borderRadius: BorderRadius.circular(
                              WorkspaceTheme.radiusFull,
                            ),
                          ),
                          child: Text(
                            isForced
                                ? 'PEMBARUAN WAJIB'
                                : 'VERSI BARU TERSEDIA',
                            style: WorkspaceTheme.labelSmall(
                              color: isForced
                                  ? WorkspaceTheme.onDangerContainer
                                  : WorkspaceTheme.limeInk,
                            ).copyWith(fontSize: 10.5, letterSpacing: 0.7),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Title.
                      Text(
                        isForced
                            ? 'Pembaruan Wajib Diperlukan'
                            : 'Update Dekat.in Tersedia',
                        textAlign: TextAlign.center,
                        style: WorkspaceTheme.headlineMd(
                          color: WorkspaceTheme.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),

                      // Version transition pill in JetBrainsMono.
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: WorkspaceTheme.warmBand,
                            borderRadius: BorderRadius.circular(
                              WorkspaceTheme.radiusFull,
                            ),
                            border: Border.all(
                              color: WorkspaceTheme.outlineVariant,
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'v${widget.currentVersion}',
                                  style: WorkspaceTheme.monoSmall(
                                    color: WorkspaceTheme.textSecondary,
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 14,
                                    color: WorkspaceTheme.textMuted,
                                  ),
                                ),
                                Text(
                                  'v${widget.info.latestVersion}',
                                  style: WorkspaceTheme.monoSmall(
                                    color: WorkspaceTheme.limeInk,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                                if (widget.info.formattedSize != null) ...[
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Text(
                                      '·',
                                      style: TextStyle(
                                        color: WorkspaceTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    widget.info.formattedSize!,
                                    style: WorkspaceTheme.monoSmall(
                                      color: WorkspaceTheme.textSecondary,
                                    ).copyWith(fontSize: 11),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Release notes panel.
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: WorkspaceTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: WorkspaceTheme.outlineVariant,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Apa yang baru:',
                              style: WorkspaceTheme.labelMedium(
                                color: WorkspaceTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 120),
                              child: SingleChildScrollView(
                                child: Text(
                                  widget.info.releaseNotes.trim().isEmpty
                                      ? 'Perbaikan performa, stabilitas, dan pembaruan tampilan terbaru.'
                                      : widget.info.releaseNotes.trim(),
                                  style: WorkspaceTheme.bodySmall(
                                    color: WorkspaceTheme.textSecondary,
                                  ).copyWith(fontSize: 12.5, height: 1.45),
                                ),
                              ),
                            ),
                            if (widget.info.apkSha256 != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'SHA-256: ${widget.info.apkSha256!.length > 12 ? '${widget.info.apkSha256!.substring(0, 12)}…' : widget.info.apkSha256!}',
                                style: WorkspaceTheme.monoSmall(
                                  color: WorkspaceTheme.textMuted,
                                ).copyWith(fontSize: 10.5),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (_feedback != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: WorkspaceTheme.warningContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _feedback!,
                            textAlign: TextAlign.center,
                            style: WorkspaceTheme.bodySmall(
                              color: WorkspaceTheme.onWarningContainer,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),

                      // Primary obsidian pill CTA with electric-lime icon.
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: const StadiumBorder(),
                          backgroundColor: WorkspaceTheme.primary,
                          foregroundColor: WorkspaceTheme.onPrimary,
                        ),
                        onPressed: _launching ? null : _handleUpdateTap,
                        icon: _launching
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: WorkspaceTheme.lime,
                                ),
                              )
                            : const Icon(
                                Icons.download_rounded,
                                size: 19,
                                color: WorkspaceTheme.lime,
                              ),
                        label: const Text('Update Sekarang'),
                      ),
                      if (!isForced) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: widget.onDismiss,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(42),
                            shape: const StadiumBorder(),
                            foregroundColor: WorkspaceTheme.textSecondary,
                          ),
                          child: const Text('Nanti Saja'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
