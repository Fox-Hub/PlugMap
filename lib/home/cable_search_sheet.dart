import 'package:flutter/material.dart';

import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../widgets/item_photo_thumb.dart';

Future<void> showCableSearchSheet({
  required BuildContext context,
  required List<CableItem> cables,
  required Set<String> activeCableIds,
  required String Function(String cableId) connectionLabelOf,
  required ValueChanged<String> onSelectInUse,
  required ValueChanged<String> onSelectSpare,
  required ValueChanged<String> onOpenItem,
}) {
  return showPlugMapPanel<void>(
    context: context,
    builder: (context) {
      Widget body({ScrollController? scrollController}) {
        return _CableSearchBody(
          cables: cables,
          activeCableIds: activeCableIds,
          connectionLabelOf: connectionLabelOf,
          scrollController: scrollController,
          onSelectInUse: (id) {
            Navigator.pop(context);
            onSelectInUse(id);
          },
          onSelectSpare: (id) {
            Navigator.pop(context);
            onSelectSpare(id);
          },
          onOpenItem: (id) {
            Navigator.pop(context);
            onOpenItem(id);
          },
        );
      }

      if (isPlugMapWide(context)) {
        return body();
      }

      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          builder: (context, scrollController) {
            return body(scrollController: scrollController);
          },
        ),
      );
    },
  );
}

enum _StatusFilter { all, inUse, spare }

class _CableSearchBody extends StatefulWidget {
  const _CableSearchBody({
    required this.cables,
    required this.activeCableIds,
    required this.connectionLabelOf,
    required this.onSelectInUse,
    required this.onSelectSpare,
    required this.onOpenItem,
    this.scrollController,
  });

  final List<CableItem> cables;
  final Set<String> activeCableIds;
  final String Function(String cableId) connectionLabelOf;
  final ScrollController? scrollController;
  final ValueChanged<String> onSelectInUse;
  final ValueChanged<String> onSelectSpare;
  final ValueChanged<String> onOpenItem;

  @override
  State<_CableSearchBody> createState() => _CableSearchBodyState();
}

class _CableSearchBodyState extends State<_CableSearchBody> {
  final _queryController = TextEditingController();
  _StatusFilter _status = _StatusFilter.all;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  bool _matches(CableItem cable, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    final haystack = [
      cable.displayName,
      cable.name,
      cable.spec,
      cable.category.label,
      cable.lengthLabel,
      if (widget.activeCableIds.contains(cable.id))
        widget.connectionLabelOf(cable.id),
    ].join(' ').toLowerCase();

    return haystack.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final query = _queryController.text;
    final matched = widget.cables.where((c) => _matches(c, query)).toList();
    final inUse = matched
        .where((c) => widget.activeCableIds.contains(c.id))
        .toList();
    final spare = matched
        .where((c) => !widget.activeCableIds.contains(c.id))
        .toList();

    final showInUse = _status != _StatusFilter.spare;
    final showSpare = _status != _StatusFilter.inUse;
    final visibleInUse = showInUse ? inUse : const <CableItem>[];
    final visibleSpare = showSpare ? spare : const <CableItem>[];
    final empty = visibleInUse.isEmpty && visibleSpare.isEmpty;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        const Text(
          'ケーブルを検索',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          '使用中と余りをまとめて探せます。名前・規格・接続先でも絞り込みできます。',
          style: TextStyle(color: PlugMapColors.slate),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _queryController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: '例: USB-C / Thunderbolt / MacBook',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.trim().isEmpty
                ? null
                : IconButton(
                    tooltip: 'クリア',
                    onPressed: () {
                      _queryController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: PlugMapColors.mist),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: PlugMapColors.mist),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in _StatusFilter.values)
              FilterChip(
                label: Text(switch (filter) {
                  _StatusFilter.all => '全部',
                  _StatusFilter.inUse => '使用中 ${inUse.length}',
                  _StatusFilter.spare => '余り ${spare.length}',
                }),
                selected: _status == filter,
                showCheckmark: false,
                onSelected: (_) => setState(() => _status = filter),
                labelStyle: TextStyle(
                  color: _status == filter
                      ? PlugMapColors.teal
                      : PlugMapColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (empty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(
                '一致するケーブルはありません',
                style: TextStyle(color: PlugMapColors.slate),
              ),
            ),
          )
        else ...[
          if (visibleInUse.isNotEmpty) ...[
            _SectionHeader(
              title: '使用中',
              count: visibleInUse.length,
              accent: PlugMapColors.teal,
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < visibleInUse.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _SearchCableCard(
                cable: visibleInUse[i],
                statusLabel: '使用中',
                statusColor: PlugMapColors.teal,
                subtitle: widget.connectionLabelOf(visibleInUse[i].id),
                onTap: () => widget.onSelectInUse(visibleInUse[i].id),
                onOpen: () => widget.onOpenItem(visibleInUse[i].id),
              ),
            ],
          ],
          if (visibleInUse.isNotEmpty && visibleSpare.isNotEmpty)
            const SizedBox(height: 18),
          if (visibleSpare.isNotEmpty) ...[
            _SectionHeader(
              title: '余り',
              count: visibleSpare.length,
              accent: PlugMapColors.spare,
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < visibleSpare.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _SearchCableCard(
                cable: visibleSpare[i],
                statusLabel: '余り',
                statusColor: PlugMapColors.spare,
                subtitle:
                    '${visibleSpare[i].spec} · ${visibleSpare[i].lengthLabel}',
                onTap: () => widget.onSelectSpare(visibleSpare[i].id),
                onOpen: () => widget.onOpenItem(visibleSpare[i].id),
              ),
            ],
          ],
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.accent,
  });

  final String title;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: PlugMapColors.mist,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: PlugMapColors.slate,
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchCableCard extends StatelessWidget {
  const _SearchCableCard({
    required this.cable,
    required this.statusLabel,
    required this.statusColor,
    required this.subtitle,
    required this.onTap,
    required this.onOpen,
  });

  final CableItem cable;
  final String statusLabel;
  final Color statusColor;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$statusLabelのケーブル、${cable.displayName}、$subtitle',
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          onLongPress: onOpen,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD9E2E8)),
            ),
            child: Row(
              children: [
                ItemPhotoThumb(
                  photoPath: cable.photoPath,
                  size: 44,
                  borderRadius: BorderRadius.circular(12),
                  backgroundColor: statusColor == PlugMapColors.teal
                      ? PlugMapColors.tealSoft
                      : PlugMapColors.mist,
                  fallback: Icon(
                    Icons.cable_rounded,
                    color: statusColor,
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
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor == PlugMapColors.teal
                                  ? PlugMapColors.tealSoft
                                  : PlugMapColors.mist,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PlugMapColors.slate,
                          fontSize: 12.5,
                          height: 1.3,
                        ),
                      ),
                    ],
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
