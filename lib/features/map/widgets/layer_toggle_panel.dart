import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_theme.dart';
import '../../../core/layers.dart';

class LayerTogglePanel extends ConsumerWidget {
  const LayerTogglePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeLayersProvider);

    return Container(
      width: 196,
      decoration: BoxDecoration(
        color: AppColors.panel.withAlpha(235),
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Text(
              'DATA LAYERS',
              style: AppTheme.mono(size: 11, color: AppColors.textDim),
            ),
          ),
          const Divider(height: 1),
          for (final def in kLayerDefs)
            _LayerRow(
              def: def,
              enabled: active.contains(def.id),
              onTap: () {
                final next = {...active};
                next.contains(def.id)
                    ? next.remove(def.id)
                    : next.add(def.id);
                ref.read(activeLayersProvider.notifier).state = next;
              },
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  final LayerDef def;
  final bool enabled;
  final VoidCallback onTap;

  const _LayerRow({
    required this.def,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: enabled ? AppColors.accent : Colors.transparent,
                border: Border.all(
                  color: enabled ? AppColors.accent : AppColors.textDim,
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                def.label,
                style: AppTheme.mono(
                  size: 11,
                  color: enabled ? AppColors.text : AppColors.textDim,
                ),
              ),
            ),
            if (def.partial)
              Text(
                'P',
                style: AppTheme.mono(size: 10, color: AppColors.warn),
              ),
          ],
        ),
      ),
    );
  }
}