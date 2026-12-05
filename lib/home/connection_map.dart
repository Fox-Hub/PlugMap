import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../theme/cable_line_colors.dart';
import '../widgets/item_photo_thumb.dart';

class ConnectionMap extends StatefulWidget {
  const ConnectionMap({
    super.key,
    required this.devices,
    required this.cables,
    required this.connections,
    required this.selectedIds,
    required this.focusedItemId,
    required this.highlightedConnectionIds,
    required this.onSelect,
    required this.onOpenItem,
    required this.onSelectSegment,
    required this.onDisconnectSegment,
    required this.onClearHighlight,
    required this.onAmbiguousSegments,
    this.onCommitMapCableOrder,
    this.expand = true,
  });

  final List<DeviceItem> devices;
  final List<CableItem> cables;
  final List<ConnectionLink> connections;
  final Set<String> selectedIds;
  final String? focusedItemId;
  final Set<String> highlightedConnectionIds;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onOpenItem;
  final ValueChanged<SelectedSegment> onSelectSegment;
  final ValueChanged<SelectedSegment> onDisconnectSegment;
  final VoidCallback onClearHighlight;

  /// 交錯などで候補が複数あるとき。親で選択シートを出す。
  final ValueChanged<List<SelectedSegment>> onAmbiguousSegments;

  /// マップ上のケーブル並びを確定したとき（上から順の id）。
  final ValueChanged<List<String>>? onCommitMapCableOrder;

  /// true: 親の高さいっぱい / false: 内容に合わせて縮む
  final bool expand;

  @override
  State<ConnectionMap> createState() => _ConnectionMapState();
}

class _ConnectionMapState extends State<ConnectionMap> {
  // 狭画面で 1px overflow が出ないよう、やや詰めたガター幅にする。
  static const _gutterNarrow = 40.0;
  static const _gutterWide = 52.0;

  /// 接続線・ノードを同じ座標系で測る（スクロール内コンテンツ）。
  final _contentKey = GlobalKey();
  late final Map<String, GlobalKey> _nodeKeys;
  Map<String, Rect> _bounds = {};
  bool _measureScheduled = false;
  List<CableItem>? _draggingCableOrder;
  String? _draggingCableId;

  double get _gutter =>
      isPlugMapWide(context) ? _gutterWide : _gutterNarrow;

  @override
  void initState() {
    super.initState();
    _nodeKeys = {
      for (final d in widget.devices) d.id: GlobalKey(),
      for (final c in widget.cables) c.id: GlobalKey(),
    };
  }

  @override
  void didUpdateWidget(covariant ConnectionMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final d in widget.devices) {
      _nodeKeys.putIfAbsent(d.id, GlobalKey.new);
    }
    for (final c in widget.cables) {
      _nodeKeys.putIfAbsent(c.id, GlobalKey.new);
    }
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      final next = _anchorBounds();
      if (!_sameBounds(_bounds, next)) {
        setState(() => _bounds = next);
      }
    });
  }

  void _moveDraggingCableTo(String targetId) {
    final order = _draggingCableOrder;
    final draggingId = _draggingCableId;
    if (order == null || draggingId == null || draggingId == targetId) return;
    final from = order.indexWhere((c) => c.id == draggingId);
    final to = order.indexWhere((c) => c.id == targetId);
    if (from < 0 || to < 0 || from == to) return;
    setState(() {
      final item = order.removeAt(from);
      order.insert(to, item);
      _draggingCableOrder = order;
    });
  }

  void _finishCableDrag() {
    final order = _draggingCableOrder;
    final commit = widget.onCommitMapCableOrder;
    setState(() {
      _draggingCableOrder = null;
      _draggingCableId = null;
    });
    if (order == null || commit == null) return;
    commit([for (final c in order) c.id]);
  }

  bool _sameBounds(Map<String, Rect> a, Map<String, Rect> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null || other != entry.value) return false;
    }
    return true;
  }

  /// カード枠の左右中央を接続点にする。
  static Offset _edgePort(Rect rect, {required bool left}) {
    return Offset(left ? rect.left : rect.right, rect.center.dy);
  }

  Map<String, Rect> _anchorBounds() {
    final contentBox =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (contentBox == null || !contentBox.hasSize) return {};

    final origin = contentBox.localToGlobal(Offset.zero);
    final bounds = <String, Rect>{};

    for (final entry in _nodeKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero) - origin;
      bounds[entry.key] = topLeft & box.size;
    }
    return bounds;
  }

  ({Offset a, Offset b})? _segmentEnds(ConnectionLink link, ConnectionSide side) {
    if (link.isDirect) {
      final leftId = link.leftDeviceId;
      final rightId = link.rightDeviceId;
      if (leftId == null || rightId == null) return null;
      final leftRect = _bounds[leftId];
      final rightRect = _bounds[rightId];
      if (leftRect == null || rightRect == null) return null;
      final left = _edgePort(leftRect, left: false);
      final right = _edgePort(rightRect, left: true);
      final mid = Offset(
        (left.dx + right.dx) / 2,
        (left.dy + right.dy) / 2,
      );
      // 直接接続も左右のすき間で扱えるよう、中点で分割
      return side == ConnectionSide.left
          ? (a: left, b: mid)
          : (a: mid, b: right);
    }

    final cableId = link.cableId;
    if (cableId == null) return null;
    final cableRect = _bounds[cableId];
    if (cableRect == null) return null;
    if (side == ConnectionSide.left) {
      final id = link.leftDeviceId;
      if (id == null) return null;
      final leftRect = _bounds[id];
      if (leftRect == null) return null;
      return (
        a: _edgePort(leftRect, left: false),
        b: _edgePort(cableRect, left: true),
      );
    }
    final id = link.rightDeviceId;
    if (id == null) return null;
    final rightRect = _bounds[id];
    if (rightRect == null) return null;
    return (
      a: _edgePort(cableRect, left: false),
      b: _edgePort(rightRect, left: true),
    );
  }

  Offset? _gutterHit(ConnectionLink link, ConnectionSide side) {
    final ends = _segmentEnds(link, side);
    if (ends == null) return null;
    return Offset(
      (ends.a.dx + ends.b.dx) / 2,
      (ends.a.dy + ends.b.dy) / 2,
    );
  }

  double _distanceToCurve(Offset point, Offset a, Offset b) {
    final c1 = Offset(a.dx + (b.dx - a.dx) * 0.45, a.dy);
    final c2 = Offset(b.dx - (b.dx - a.dx) * 0.45, b.dy);
    var best = double.infinity;
    for (var i = 0; i <= 28; i++) {
      final t = i / 28;
      final mt = 1 - t;
      final pt = Offset(
        mt * mt * mt * a.dx +
            3 * mt * mt * t * c1.dx +
            3 * mt * t * t * c2.dx +
            t * t * t * b.dx,
        mt * mt * mt * a.dy +
            3 * mt * mt * t * c1.dy +
            3 * mt * t * t * c2.dy +
            t * t * t * b.dy,
      );
      best = math.min(best, (pt - point).distance);
    }
    return best;
  }

  void _onGutterTap(ConnectionSide side, Offset globalPosition) {
    final contentBox =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (contentBox == null) return;
    final local = contentBox.globalToLocal(globalPosition);

    final highlighted = widget.highlightedConnectionIds;
    var links = widget.connections.where((c) {
      final ends = _segmentEnds(c, side);
      return ends != null;
    });
    // フォーカス中はハイライト経路だけを対象にする
    if (highlighted.isNotEmpty) {
      links = links.where((c) => highlighted.contains(c.id));
    }

    final scored = <({SelectedSegment segment, double dist})>[];
    for (final link in links) {
      final ends = _segmentEnds(link, side)!;
      scored.add((
        segment: SelectedSegment(connectionId: link.id, side: side),
        dist: _distanceToCurve(local, ends.a, ends.b),
      ));
    }
    if (scored.isEmpty) return;
    scored.sort((a, b) => a.dist.compareTo(b.dist));

    final near = scored.where((s) => s.dist <= 48).toList();
    if (near.isEmpty) return;

    // 2位との差が小さいときは交錯とみなして選択シートへ
    final ambiguous = near.length >= 2 && (near[1].dist - near[0].dist) <= 16;
    if (ambiguous) {
      widget.onAmbiguousSegments([for (final s in near) s.segment]);
      return;
    }
    widget.onSelectSegment(near.first.segment);
  }

  List<Widget> _unlinkOverlays() {
    final overlays = <Widget>[];
    for (final link in widget.connections) {
      if (!widget.highlightedConnectionIds.contains(link.id)) continue;
      for (final side in ConnectionSide.values) {
        final hit = _gutterHit(link, side);
        if (hit == null) continue;
        final segment = SelectedSegment(connectionId: link.id, side: side);
        overlays.add(
          Positioned(
            left: hit.dx - 15,
            top: hit.dy - 15,
            child: _UnlinkHandle(
              onTap: () => widget.onDisconnectSegment(segment),
            ),
          ),
        );
      }
    }
    return overlays;
  }

  Set<String> get _highlightedNodeIds {
    final ids = <String>{
      if (widget.focusedItemId != null) widget.focusedItemId!,
    };
    for (final link in widget.connections) {
      if (!widget.highlightedConnectionIds.contains(link.id)) continue;
      if (link.cableId != null) ids.add(link.cableId!);
      if (link.leftDeviceId != null) ids.add(link.leftDeviceId!);
      if (link.rightDeviceId != null) ids.add(link.rightDeviceId!);
    }
    return ids;
  }

  Widget _gutterDetector(ConnectionSide side) {
    return SizedBox(
      width: _gutter,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          _onGutterTap(side, details.globalPosition);
        },
        child: const SizedBox.expand(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _scheduleMeasure();

    final involved = {
      for (final c in widget.connections) ...[
        if (c.leftDeviceId != null) c.leftDeviceId!,
        if (c.rightDeviceId != null) c.rightDeviceId!,
      ],
      ...widget.selectedIds,
    };
    final allLeft =
        widget.devices.where((d) => d.ioRole.isLeftColumn).toList();
    final allRight =
        widget.devices.where((d) => d.ioRole.isRightColumn).toList();
    final leftOnMap =
        allLeft.where((d) => involved.contains(d.id)).toList();
    final rightOnMap =
        allRight.where((d) => involved.contains(d.id)).toList();
    final leftPool =
        allLeft.where((d) => !involved.contains(d.id)).toList();
    final rightPool =
        allRight.where((d) => !involved.contains(d.id)).toList();

    final mapCableIds = {
      for (final c in widget.connections)
        if (c.isActive && c.cableId != null) c.cableId!,
      ...widget.selectedIds.intersection(
        widget.cables.map((c) => c.id).toSet(),
      ),
    };
    final sortedMapCables = widget.cables
        .where((c) => mapCableIds.contains(c.id))
        .toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });
    final mapCables = _draggingCableOrder ?? sortedMapCables;
    final cableById = {for (final c in widget.cables) c.id: c};
    final highlighted = _highlightedNodeIds;
    final expand = widget.expand;
    final canReorderCables =
        widget.onCommitMapCableOrder != null && sortedMapCables.length > 1;

    final columns = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _NodeColumn(
            title: '出力',
            children: [
              for (final device in leftOnMap)
                _MapNode(
                  key: _nodeKeys[device.id],
                  title: device.displayName,
                  subtitle: device.name.trim().isEmpty
                      ? device.ioRole.label
                      : device.kind,
                  icon: Icons.outbox_rounded,
                  photoPath: device.photoPath,
                  hasMemo: device.memo.trim().isNotEmpty,
                  selected: widget.selectedIds.contains(device.id),
                  pathHighlighted: highlighted.contains(device.id),
                  accent: PlugMapColors.ink,
                  onTap: () => widget.onSelect(device.id),
                  onOpen: () => widget.onOpenItem(device.id),
                ),
              if (leftPool.isNotEmpty) ...[
                const SizedBox(height: 10),
                _PoolChips(
                  items: [
                    for (final d in leftPool)
                      (
                        id: d.id,
                        label: d.displayName,
                        photoPath: d.photoPath,
                        hasMemo: d.memo.trim().isNotEmpty,
                      ),
                  ],
                  selectedIds: widget.selectedIds,
                  onSelect: widget.onSelect,
                  onOpen: widget.onOpenItem,
                ),
              ],
            ],
          ),
        ),
        _gutterDetector(ConnectionSide.left),
        Expanded(
          child: _NodeColumn(
            title: 'ケーブル',
            children: [
              for (final cable in mapCables)
                KeyedSubtree(
                  key: _nodeKeys[cable.id],
                  child: _ReorderableCableSlot(
                    cableId: cable.id,
                    enabled: canReorderCables,
                    dragging: _draggingCableId == cable.id,
                    onDragStarted: () {
                      setState(() {
                        _draggingCableOrder = List<CableItem>.from(mapCables);
                        _draggingCableId = cable.id;
                      });
                    },
                    onDragEnded: _finishCableDrag,
                    onHoverCableId: _moveDraggingCableTo,
                    buildNode: ({Key? key}) => _MapNode(
                      key: key,
                      title: cable.displayName,
                      subtitle: cable.name.trim().isEmpty
                          ? cable.lengthLabel
                          : '${cable.spec} · ${cable.lengthLabel}',
                      icon: Icons.cable_rounded,
                      photoPath: cable.photoPath,
                      hasMemo: cable.memo.trim().isNotEmpty,
                      selected: widget.selectedIds.contains(cable.id),
                      pathHighlighted: highlighted.contains(cable.id),
                      accent: cableLineColorById(cable.lineColorId).color,
                      lineColor: cableLineColorById(cable.lineColorId).color,
                      openOnLongPress: false,
                      onTap: () => widget.onSelect(cable.id),
                      onOpen: () => widget.onOpenItem(cable.id),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _gutterDetector(ConnectionSide.right),
        Expanded(
          child: _NodeColumn(
            title: '入力 / I/O',
            children: [
              for (final device in rightOnMap)
                _MapNode(
                  key: _nodeKeys[device.id],
                  title: device.displayName,
                  subtitle: device.name.trim().isEmpty
                      ? device.ioRole.label
                      : device.kind,
                  icon: device.ioRole == DeviceIoRole.io
                      ? Icons.hub_rounded
                      : Icons.input_rounded,
                  photoPath: device.photoPath,
                  hasMemo: device.memo.trim().isNotEmpty,
                  selected: widget.selectedIds.contains(device.id),
                  pathHighlighted: highlighted.contains(device.id),
                  accent: PlugMapColors.copper,
                  onTap: () => widget.onSelect(device.id),
                  onOpen: () => widget.onOpenItem(device.id),
                ),
              if (rightPool.isNotEmpty) ...[
                const SizedBox(height: 10),
                _PoolChips(
                  items: [
                    for (final d in rightPool)
                      (
                        id: d.id,
                        label: d.displayName,
                        photoPath: d.photoPath,
                        hasMemo: d.memo.trim().isNotEmpty,
                      ),
                  ],
                  selectedIds: widget.selectedIds,
                  onSelect: widget.onSelect,
                  onOpen: widget.onOpenItem,
                ),
              ],
            ],
          ),
        ),
      ],
    );

    // 線・ノード・解除ハンドルを同一コンテンツ内に置き、スクロール時の再計測を不要にする。
    Widget buildMapContent({double minHeight = 0}) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(
          key: _contentKey,
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 16, 10, 16),
              child: IntrinsicHeight(child: columns),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ConnectionPainter(
                    connections: widget.connections,
                    bounds: _bounds,
                    cableById: cableById,
                    highlightedConnectionIds: widget.highlightedConnectionIds,
                  ),
                ),
              ),
            ),
            ..._unlinkOverlays(),
          ],
        ),
      );
    }

    final mapChild = expand
        ? LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: buildMapContent(minHeight: constraints.maxHeight),
              );
            },
          )
        : buildMapContent();

    return Container(
      width: double.infinity,
      height: expand ? double.infinity : null,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFEFF6F5),
            Color(0xFFF7FAFC),
            Color(0xFFE8F0F4),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD7E2E8)),
      ),
      clipBehavior: Clip.none,
      child: GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        onTap: widget.onClearHighlight,
        child: mapChild,
      ),
    );
  }
}

class _ReorderableCableSlot extends StatefulWidget {
  const _ReorderableCableSlot({
    required this.cableId,
    required this.buildNode,
    required this.enabled,
    required this.dragging,
    required this.onDragStarted,
    required this.onDragEnded,
    required this.onHoverCableId,
  });

  final String cableId;
  final Widget Function({Key? key}) buildNode;
  final bool enabled;
  final bool dragging;
  final VoidCallback onDragStarted;
  final VoidCallback onDragEnded;
  final ValueChanged<String> onHoverCableId;

  @override
  State<_ReorderableCableSlot> createState() => _ReorderableCableSlotState();
}

class _ReorderableCableSlotState extends State<_ReorderableCableSlot> {
  final _slotKey = GlobalKey();

  double _slotWidth() {
    final box = _slotKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return 120;
    return box.size.width;
  }

  double _slotHeight() {
    final box = _slotKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return 72;
    return box.size.height;
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.buildNode();
    if (!widget.enabled) return node;

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != widget.cableId,
      onMove: (details) {
        if (details.data != widget.cableId) {
          widget.onHoverCableId(widget.cableId);
        }
      },
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty && !widget.dragging;
        return LongPressDraggable<String>(
          data: widget.cableId,
          axis: Axis.vertical,
          delay: const Duration(milliseconds: 180),
          hapticFeedbackOnStart: true,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          onDragStarted: widget.onDragStarted,
          onDragEnd: (_) => widget.onDragEnded(),
          feedback: Material(
            color: Colors.transparent,
            elevation: 10,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: _slotWidth(),
              child: Opacity(
                opacity: 0.95,
                child: widget.buildNode(),
              ),
            ),
          ),
          childWhenDragging: SizedBox(
            width: double.infinity,
            height: _slotHeight(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PlugMapColors.tealSoft.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PlugMapColors.teal, width: 1.2),
              ),
            ),
          ),
          child: AnimatedContainer(
            key: _slotKey,
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hovering ? PlugMapColors.teal : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: node,
          ),
        );
      },
    );
  }
}

class _NodeColumn extends StatelessWidget {
  const _NodeColumn({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  List<Widget> get _nodes {
    if (children.isEmpty) {
      return const [
        Text(
          '—',
          textAlign: TextAlign.center,
          style: TextStyle(color: PlugMapColors.slate),
        ),
      ];
    }
    return [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(height: 14),
        children[i],
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: PlugMapColors.slate,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 12),
        ..._nodes,
      ],
    );
  }
}

class _PoolChips extends StatelessWidget {
  const _PoolChips({
    required this.items,
    required this.selectedIds,
    required this.onSelect,
    required this.onOpen,
  });

  final List<
      ({
        String id,
        String label,
        String? photoPath,
        bool hasMemo,
      })> items;
  final Set<String> selectedIds;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'ほか',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: PlugMapColors.slate,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        // 列幅いっぱいに並べて overflow を防ぐ（Wrap + 非制約 Row が原因だった）
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          _PoolChip(
            label: items[i].label,
            photoPath: items[i].photoPath,
            hasMemo: items[i].hasMemo,
            selected: selectedIds.contains(items[i].id),
            onSelect: () => onSelect(items[i].id),
            onOpen: () => onOpen(items[i].id),
          ),
        ],
      ],
    );
  }
}

class _PoolChip extends StatelessWidget {
  const _PoolChip({
    required this.label,
    required this.photoPath,
    required this.hasMemo,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
  });

  final String label;
  final String? photoPath;
  final bool hasMemo;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoPath != null && photoPath!.isNotEmpty;
    return Semantics(
      button: true,
      label: '$label。タップで選択、詳細ボタンで詳細',
      child: Material(
        color: selected
            ? PlugMapColors.tealSoft
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onSelect,
          onLongPress: onOpen,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? PlugMapColors.teal : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                if (hasPhoto) ...[
                  ItemPhotoThumb(
                    photoPath: photoPath,
                    size: 16,
                    borderRadius: BorderRadius.circular(4),
                    fallback: const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 6),
                ] else if (hasMemo) ...[
                  const ItemMemoMark(size: 12),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (hasPhoto && hasMemo) ...[
                  const SizedBox(width: 2),
                  const ItemMemoMark(size: 11),
                ],
                Tooltip(
                  message: '詳細',
                  child: InkWell(
                    onTap: onOpen,
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 22,
                      height: 22,
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: PlugMapColors.slate,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapNode extends StatelessWidget {
  const _MapNode({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
    required this.onOpen,
    this.photoPath,
    this.hasMemo = false,
    this.pathHighlighted = false,
    this.lineColor,
    this.openOnLongPress = true,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? photoPath;
  final bool hasMemo;
  final bool selected;
  final bool pathHighlighted;
  final Color accent;
  final Color? lineColor;
  final bool openOnLongPress;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final emphasized = selected || pathHighlighted;
    final hasPhoto = photoPath != null && photoPath!.isNotEmpty;
    final borderAccent = lineColor ??
        (emphasized ? PlugMapColors.lineBright : Colors.transparent);
    return Semantics(
      button: true,
      label: openOnLongPress
          ? '$title、$subtitle。タップで選択、長押しまたは詳細ボタンで詳細'
          : '$title、$subtitle。タップで選択、長押しで並べ替え、詳細ボタンで詳細',
      child: Material(
        color: emphasized
            ? PlugMapColors.tealSoft
            : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: openOnLongPress ? onOpen : null,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(8, 6, 6, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              // 幅を常に固定し、選択時の border 増減で overflow しないようにする。
              border: Border.all(
                color: lineColor != null
                    ? borderAccent.withValues(alpha: emphasized ? 1 : 0.55)
                    : (emphasized
                        ? PlugMapColors.lineBright
                        : Colors.transparent),
                width: 1.5,
              ),
            ),
            // 狭列向け: 写真はタイトルと横並びせず、ヘッダは小さく固定する。
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (hasPhoto)
                      ItemPhotoThumb(
                        photoPath: photoPath,
                        size: 18,
                        borderRadius: BorderRadius.circular(5),
                        fallback: Icon(icon, size: 13, color: accent),
                      )
                    else
                      Icon(icon, size: 14, color: accent),
                    const Spacer(),
                    if (hasMemo) ...[
                      const ItemMemoMark(size: 12),
                      const SizedBox(width: 2),
                    ],
                    Tooltip(
                      message: '詳細',
                      child: InkWell(
                        onTap: onOpen,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 20,
                          height: 20,
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: PlugMapColors.slate,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  softWrap: true,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: PlugMapColors.slate.withValues(alpha: 0.9),
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnlinkHandle extends StatelessWidget {
  const _UnlinkHandle({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'この接続を切断',
      child: Tooltip(
        message: '切断',
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          elevation: 3,
          shadowColor: PlugMapColors.line.withValues(alpha: 0.4),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: PlugMapColors.lineBright, width: 1.8),
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 16,
                color: PlugMapColors.line,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionPainter extends CustomPainter {
  _ConnectionPainter({
    required this.connections,
    required this.bounds,
    required this.cableById,
    required this.highlightedConnectionIds,
  });

  final List<ConnectionLink> connections;
  final Map<String, Rect> bounds;
  final Map<String, CableItem> cableById;
  final Set<String> highlightedConnectionIds;

  static Offset _edgePort(Rect rect, {required bool left}) {
    return Offset(left ? rect.left : rect.right, rect.center.dy);
  }

  CableLineColor _colorFor(ConnectionLink link) {
    final cableId = link.cableId;
    if (cableId == null) return cableLineColorById(null);
    return cableLineColorById(cableById[cableId]?.lineColorId);
  }

  Path _segmentPath(Offset a, Offset b) {
    return Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(
        a.dx + (b.dx - a.dx) * 0.45,
        a.dy,
        b.dx - (b.dx - a.dx) * 0.45,
        b.dy,
        b.dx,
        b.dy,
      );
  }

  void _drawSegment(
    Canvas canvas,
    Offset a,
    Offset b, {
    required bool selected,
    required bool dimmed,
    required CableLineColor lineColor,
  }) {
    final path = _segmentPath(a, b);
    final alphaScale = dimmed ? 0.35 : 1.0;
    final tone = selected ? lineColor.bright : lineColor.color;

    final halo = Paint()
      ..color = Colors.white.withValues(alpha: 0.95 * alphaScale)
      ..strokeWidth = selected ? 10 : 5.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final glow = Paint()
      ..color = tone.withValues(alpha: (selected ? 0.45 : 0.18) * alphaScale)
      ..strokeWidth = selected ? 8 : 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final core = Paint()
      ..color = tone.withValues(alpha: alphaScale)
      ..strokeWidth = selected ? 4.4 : 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, halo);
    canvas.drawPath(path, glow);
    canvas.drawPath(path, core);
  }

  void _drawJoint(
    Canvas canvas,
    Offset point, {
    required bool selected,
    required bool dimmed,
    required CableLineColor lineColor,
  }) {
    final alpha = dimmed ? 0.35 : 1.0;
    final tone = selected ? lineColor.bright : lineColor.color;
    canvas.drawCircle(
      point,
      selected ? 6.0 : 4.2,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      point,
      selected ? 4.4 : 3.0,
      Paint()..color = tone.withValues(alpha: alpha),
    );
  }

  void _paintLink(
    Canvas canvas,
    ConnectionLink link, {
    required bool selected,
    required bool dimmed,
  }) {
    final leftId = link.leftDeviceId;
    final rightId = link.rightDeviceId;
    final leftRect = leftId == null ? null : bounds[leftId];
    final rightRect = rightId == null ? null : bounds[rightId];
    final lineColor = _colorFor(link);

    if (link.isDirect) {
      if (leftRect != null && rightRect != null) {
        final left = _edgePort(leftRect, left: false);
        final right = _edgePort(rightRect, left: true);
        _drawSegment(
          canvas,
          left,
          right,
          selected: selected,
          dimmed: dimmed,
          lineColor: lineColor,
        );
        _drawJoint(
          canvas,
          left,
          selected: selected,
          dimmed: dimmed,
          lineColor: lineColor,
        );
        _drawJoint(
          canvas,
          right,
          selected: selected,
          dimmed: dimmed,
          lineColor: lineColor,
        );
      }
      return;
    }

    final cableId = link.cableId;
    final cableRect = cableId == null ? null : bounds[cableId];

    if (leftRect != null && cableRect != null) {
      final left = _edgePort(leftRect, left: false);
      final cableLeft = _edgePort(cableRect, left: true);
      _drawSegment(
        canvas,
        left,
        cableLeft,
        selected: selected,
        dimmed: dimmed,
        lineColor: lineColor,
      );
      _drawJoint(
        canvas,
        left,
        selected: selected,
        dimmed: dimmed,
        lineColor: lineColor,
      );
      _drawJoint(
        canvas,
        cableLeft,
        selected: selected,
        dimmed: dimmed,
        lineColor: lineColor,
      );
    }
    if (cableRect != null && rightRect != null) {
      final cableRight = _edgePort(cableRect, left: false);
      final right = _edgePort(rightRect, left: true);
      _drawSegment(
        canvas,
        cableRight,
        right,
        selected: selected,
        dimmed: dimmed,
        lineColor: lineColor,
      );
      _drawJoint(
        canvas,
        cableRight,
        selected: selected,
        dimmed: dimmed,
        lineColor: lineColor,
      );
      _drawJoint(
        canvas,
        right,
        selected: selected,
        dimmed: dimmed,
        lineColor: lineColor,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final hasSelection = highlightedConnectionIds.isNotEmpty;

    for (final link in connections) {
      if (highlightedConnectionIds.contains(link.id)) continue;
      _paintLink(canvas, link, selected: false, dimmed: hasSelection);
    }
    for (final link in connections) {
      if (!highlightedConnectionIds.contains(link.id)) continue;
      _paintLink(canvas, link, selected: true, dimmed: false);
    }
  }

  @override
  bool shouldRepaint(covariant _ConnectionPainter oldDelegate) {
    return oldDelegate.connections != connections ||
        oldDelegate.bounds != bounds ||
        oldDelegate.cableById != cableById ||
        oldDelegate.highlightedConnectionIds != highlightedConnectionIds;
  }
}
