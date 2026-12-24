import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import 'camera_entity.dart';
import 'cameras_provider.dart';

/// Floating panel that displays the selected camera's live snapshot feed.
/// Auto-refreshes the JPEG snapshot every 10 seconds using a cache-busting
/// query parameter so Image.network fetches a fresh frame.
class CameraFeedPanel extends ConsumerStatefulWidget {
  const CameraFeedPanel({super.key});

  @override
  ConsumerState<CameraFeedPanel> createState() => _CameraFeedPanelState();
}

class _CameraFeedPanelState extends ConsumerState<CameraFeedPanel> {
  Timer? _refreshTimer;
  int _nonce = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        setState(() => _nonce = DateTime.now().millisecondsSinceEpoch);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  String _cacheBusted(String url) {
    final sep = url.contains('?') ? '&' : '?';
    return '$url${sep}cb=$_nonce';
  }

  @override
  Widget build(BuildContext context) {
    // Reset snapshot immediately when the selected camera changes.
    ref.listen<CameraEntity?>(selectedCameraProvider, (prev, next) {
      if (prev?.id != next?.id) {
        setState(() => _nonce = DateTime.now().millisecondsSinceEpoch);
      }
    });

    final cam = ref.watch(selectedCameraProvider);
    if (cam == null) return const SizedBox.shrink();

    final liveUrl = _cacheBusted(cam.imageUrl);
    final externalUrl = cam.videoUrl ?? cam.imageUrl;

    return Container(
      width: 380,
      decoration: BoxDecoration(
        color: AppColors.panel.withAlpha(242),
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    cam.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.mono(size: 11, color: AppColors.text),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16, color: AppColors.textDim),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  onPressed: () {
                    ref.read(selectedCameraIdProvider.notifier).state = null;
                  },
                ),
              ],
            ),
          ),

          // Live snapshot
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: Image.network(
                liveUrl,
                key: ValueKey('${cam.id}_$_nonce'),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.videocam_off,
                            color: AppColors.warn, size: 28),
                        const SizedBox(height: 6),
                        Text(
                          'Snapshot unavailable',
                          style: AppTheme.mono(size: 11, color: AppColors.warn),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

          // Metadata + controls
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${cam.latitude.toStringAsFixed(4)}, ${cam.longitude.toStringAsFixed(4)}',
                      style: AppTheme.mono(size: 10, color: AppColors.textDim),
                    ),
                    const Spacer(),
                    Text(
                      cam.source.toUpperCase(),
                      style: AppTheme.mono(size: 10, color: AppColors.accent),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _ActionButton(
                      label: 'REFRESH',
                      onTap: () {
                        setState(
                                () => _nonce = DateTime.now().millisecondsSinceEpoch);
                      },
                    ),
                    const SizedBox(width: 8),
                    _ActionButton(
                      label: cam.videoUrl != null ? 'OPEN STREAM' : 'OPEN IMAGE',
                      onTap: () async {
                        final uri = Uri.tryParse(externalUrl);
                        if (uri != null) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                    ),
                    const Spacer(),
                    Text(
                      'LIVE · 10s',
                      style: AppTheme.mono(size: 10, color: AppColors.textDim),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ActionButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(3),
          color: AppColors.bg,
        ),
        child: Text(
          label,
          style: AppTheme.mono(size: 10, color: AppColors.accent),
        ),
      ),
    );
  }
}