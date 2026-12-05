import 'package:flutter/material.dart';

import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../widgets/item_photo_thumb.dart';

class SpareSection extends StatelessWidget {
  const SpareSection({
    super.key,
    required this.cables,
    required this.filter,
    required this.onFilterChanged,
    required this.selectedId,
    required this.onSelect,
    required this.onOpenItem,
  });

  final List<CableItem> cables;
  final CableCategory filter;
  final ValueChanged<CableCategory> onFilterChanged;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final filters = const [
      CableCategory.all,
      CableCategory.usb,
      CableCategory.hdmi,
      CableCategory.display,
      CableCategory.audio,
      CableCategory.power,
      CableCategory.other,
    ];

    final visible = filter == CableCategory.all
        ? cables
        : cables.where((c) => c.category == filter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              '余り',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: PlugMapColors.mist,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${visible.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: PlugMapColors.slate,
                ),
              ),
            ),
            const Spacer(),
            const Flexible(
              child: Text(
                '未接続のケーブル',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: PlugMapColors.slate,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = filters[index];
              final selected = filter == category;
              return FilterChip(
                label: Text(category.label),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => onFilterChanged(category),
                labelStyle: TextStyle(
                  color: selected ? PlugMapColors.teal : PlugMapColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 28),
            alignment: Alignment.center,
            child: const Text(
              'この条件の余りはありません',
              style: TextStyle(color: PlugMapColors.slate),
            ),
          )
        else
          ...[
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _SpareCard(
                cable: visible[i],
                selected: selectedId == visible[i].id,
                onTap: () => onSelect(visible[i].id),
                onOpen: () => onOpenItem(visible[i].id),
              ),
            ],
          ],
      ],
    );
  }
}

class _SpareCard extends StatelessWidget {
  const _SpareCard({
    required this.cable,
    required this.selected,
    required this.onTap,
    required this.onOpen,
  });

  final CableItem cable;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${cable.displayName}、${cable.spec}、${cable.lengthLabel}。タップで選択、詳細ボタンで詳細',
      child: Material(
        color: selected ? PlugMapColors.tealSoft : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          onLongPress: onOpen,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? PlugMapColors.teal : const Color(0xFFD9E2E8),
              ),
            ),
            child: Row(
              children: [
                ItemPhotoThumb(
                  photoPath: cable.photoPath,
                  size: 44,
                  borderRadius: BorderRadius.circular(12),
                  fallback: const Icon(
                    Icons.cable_rounded,
                    color: PlugMapColors.spare,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              cable.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          if (cable.memo.trim().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            const ItemMemoMark(size: 14),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${cable.spec} · ${cable.lengthLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PlugMapColors.slate,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: PlugMapColors.mist,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    cable.category.label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PlugMapColors.slate,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '詳細',
                  onPressed: onOpen,
                  icon: const Icon(Icons.info_outline_rounded),
                  color: PlugMapColors.slate,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
