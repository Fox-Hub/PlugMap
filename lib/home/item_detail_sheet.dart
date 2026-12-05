import 'package:flutter/material.dart';

import '../data/cable_specs.dart';
import '../data/device_cable_hints.dart';
import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../theme/cable_line_colors.dart';
import '../widgets/item_photo_fields.dart';
import 'cable_spec_picker.dart';

Future<void> showDeviceDetailSheet({
  required BuildContext context,
  required DeviceItem device,
  required List<SpecSuggestion> suggestions,
  required VoidCallback onEditDevice,
  required VoidCallback onDeleteDevice,
  required ValueChanged<CableItem> onUseSuggestedCable,
  required ValueChanged<String> onAddCableForSpec,
}) {
  return showPlugMapPanel<void>(
    context: context,
    builder: (context) {
      return SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxHeight = isPlugMapWide(context)
                ? double.infinity
                : plugMapSheetHeight(
                    constraints,
                    MediaQuery.sizeOf(context).height,
                  );
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: PlugMapColors.mist,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        device.ioRole == DeviceIoRole.output
                            ? Icons.outbox_rounded
                            : device.ioRole == DeviceIoRole.io
                                ? Icons.hub_rounded
                                : Icons.input_rounded,
                        color: PlugMapColors.ink,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            device.displayName,
                            style: PlugMapTextStyles.sheetEntityTitle,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${device.kind} · ${device.ioRole.label}',
                            style: const TextStyle(
                              color: PlugMapColors.slate,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '閉じる',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ItemPhotoMemoDetail(
                  photoPath: device.photoPath,
                  memo: device.memo,
                  onEdit: () {
                    Navigator.pop(context);
                    onEditDevice();
                  },
                ),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'おすすめの規格',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${device.kind} なら、このあたりの可能性が高めです',
                    style: const TextStyle(
                      color: PlugMapColors.slate,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final suggestion in suggestions)
                    _SuggestionCard(
                      suggestion: suggestion,
                      onUseSpare: (cable) {
                        Navigator.pop(context);
                        onUseSuggestedCable(cable);
                      },
                      onAddForSpec: () {
                        Navigator.pop(context);
                        onAddCableForSpec(suggestion.specLabel);
                      },
                    ),
                ],
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    onEditDevice();
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('編集'),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: const Text('デバイスを削除'),
                          content: Text(
                            '「${device.displayName}」を削除しますか？関連する接続も外れます。',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('キャンセル'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('削除'),
                            ),
                          ],
                        );
                      },
                    );
                    if (confirmed != true || !context.mounted) return;
                    Navigator.pop(context);
                    onDeleteDevice();
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: Text(
                    'デバイスを削除',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.onUseSpare,
    required this.onAddForSpec,
  });

  final SpecSuggestion suggestion;
  final ValueChanged<CableItem> onUseSpare;
  final VoidCallback onAddForSpec;

  @override
  Widget build(BuildContext context) {
    final option = suggestion.option;
    final spare = suggestion.matchingSpares.firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PlugMapColors.mist.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (option != null)
                    ConnectorPairVisual(
                      left: option.left,
                      right: option.right,
                      compact: true,
                    )
                  else
                    const ConnectorGlyph(
                      kind: ConnectorKind.usbC,
                      size: 40,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          suggestion.specLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          suggestion.reason,
                          style: const TextStyle(
                            color: PlugMapColors.slate,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (spare != null) ...[
                FilledButton.tonal(
                  onPressed: () => onUseSpare(spare),
                  child: Text('余り「${spare.displayName}」で接続'),
                ),
                const SizedBox(height: 4),
              ],
              TextButton(
                onPressed: onAddForSpec,
                child: const Text('この規格のケーブルを追加'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showCableDetailSheet({
  required BuildContext context,
  required CableItem cable,
  required VoidCallback onEditCable,
  required VoidCallback onDeleteCable,
}) {
  return showPlugMapPanel<void>(
    context: context,
    builder: (context) {
      return SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxHeight = isPlugMapWide(context)
                ? double.infinity
                : plugMapSheetHeight(
                    constraints,
                    MediaQuery.sizeOf(context).height,
                  );
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: cableLineColorById(cable.lineColorId)
                            .color
                            .withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.cable_rounded,
                        color: cableLineColorById(cable.lineColorId).color,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cable.displayName,
                            style: PlugMapTextStyles.sheetEntityTitle,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${cable.category.label} · ${cable.lengthLabel}',
                            style: const TextStyle(
                              color: PlugMapColors.slate,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '閉じる',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ItemPhotoMemoDetail(
                  photoPath: cable.photoPath,
                  memo: cable.memo,
                  onEdit: () {
                    Navigator.pop(context);
                    onEditCable();
                  },
                ),
                _DetailRow(label: '規格', value: cable.spec),
                const SizedBox(height: 8),
                _DetailRow(
                  label: '線の色',
                  value: cableLineColorById(cable.lineColorId).label,
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    onEditCable();
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('編集'),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: const Text('ケーブルを削除'),
                          content: Text(
                            '「${cable.displayName}」を削除しますか？関連する接続も外れます。',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('キャンセル'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('削除'),
                            ),
                          ],
                        );
                      },
                    );
                    if (confirmed != true || !context.mounted) return;
                    Navigator.pop(context);
                    onDeleteCable();
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: Text(
                    'ケーブルを削除',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(
                color: PlugMapColors.slate,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
