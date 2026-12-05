import 'package:flutter/material.dart';

import '../auth/auth_controller.dart';
import '../data/device_cable_hints.dart';
import '../data/inventory_store.dart';
import '../data/item_photo_store.dart';
import '../data/sync_inventory_store.dart';
import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../data/tutorial_prefs.dart';
import 'account_sheet.dart';
import 'add_item_sheet.dart';
import 'cable_search_sheet.dart';
import 'connection_map.dart';
import 'connection_pick_sheet.dart';
import 'item_detail_sheet.dart';
import 'spare_section.dart';
import 'spare_sheet.dart';
import 'tutorial_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.store,
    this.auth,
    this.initialSnapshot,
  });

  final InventoryStore? store;
  final AuthController? auth;

  /// テスト用。渡すと非同期読込をスキップする。
  final InventorySnapshot? initialSnapshot;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final AuthController _auth = widget.auth ?? AuthController();
  late final SyncInventoryStore _syncStore = SyncInventoryStore(
    local: widget.store ?? InventoryStore(),
    auth: _auth,
  );
  final _devices = <DeviceItem>[];
  final _cables = <CableItem>[];
  final _connections = <ConnectionLink>[];
  bool _ready = false;
  var _ownsAuth = false;

  /// 接続の1点目
  String? _linkAnchorId;
  String? _focusedItemId;
  String? _highlightedConnectionId;
  CableCategory _spareFilter = CableCategory.all;
  var _openingRecoverySheet = false;
  var _recoveryPromptHandled = false;
  var _tutorialPromptHandled = false;

  @override
  void initState() {
    super.initState();
    _ownsAuth = widget.auth == null;
    WidgetsBinding.instance.addObserver(this);
    _auth.addListener(_onAuthChanged);
    final initial = widget.initialSnapshot;
    if (initial != null) {
      _applySnapshot(initial);
      _ready = true;
    } else {
      _loadInventory();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeOpenPasswordRecovery();
      _maybeShowTutorial();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_onAuthChanged);
    if (_ownsAuth) {
      _auth.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _maybeOpenPasswordRecovery();
      if (_ready && _auth.isSignedIn && !_auth.passwordRecoveryPending) {
        _reconcileFromCloud(silent: true);
      }
    }
  }

  void _onAuthChanged() {
    if (!_auth.passwordRecoveryPending) {
      _recoveryPromptHandled = false;
    }
    _maybeOpenPasswordRecovery();
  }

  Future<void> _maybeOpenPasswordRecovery() async {
    if (!mounted ||
        !_auth.passwordRecoveryPending ||
        _openingRecoverySheet ||
        _recoveryPromptHandled) {
      return;
    }
    _openingRecoverySheet = true;
    _recoveryPromptHandled = true;
    try {
      await _showAccountSheet();
    } finally {
      _openingRecoverySheet = false;
    }
  }

  Future<void> _maybeShowTutorial() async {
    // テストの initialSnapshot 注入時や、リカバリー導線中は出さない
    if (!mounted ||
        widget.initialSnapshot != null ||
        _tutorialPromptHandled ||
        !_ready ||
        _auth.passwordRecoveryPending ||
        _openingRecoverySheet) {
      return;
    }
    _tutorialPromptHandled = true;
    final seen = await TutorialPrefs.hasSeen();
    if (!mounted || seen) return;
    await showAppTutorial(context);
  }

  Future<void> _showTutorialAgain() async {
    await showAppTutorial(context, force: true);
  }

  void _applySnapshot(InventorySnapshot snapshot) {
    _devices
      ..clear()
      ..addAll(snapshot.devices);
    _cables
      ..clear()
      ..addAll(snapshot.cables);
    _connections
      ..clear()
      ..addAll(snapshot.connections);
  }

  InventorySnapshot _currentSnapshot() {
    return InventorySnapshot(
      devices: List<DeviceItem>.from(_devices),
      cables: List<CableItem>.from(_cables),
      connections: List<ConnectionLink>.from(_connections),
    );
  }

  Future<void> _loadInventory() async {
    final result = await _syncStore.loadAndMaybeSync();
    if (!mounted) return;
    setState(() {
      _applySnapshot(result.snapshot);
      _ready = true;
    });
    if (result.recoveredFromCorruption) {
      _showMessage('保存データが読み取れなかったため、空の状態で復旧しました');
    }
    if (result.syncError != null) {
      _showMessage(result.syncError!);
    } else if (result.appliedFromCloud) {
      _showMessage('クラウドの新しいデータを反映しました');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowTutorial();
    });
  }

  Future<void> _persistInventory() async {
    final result = await _syncStore.save(_currentSnapshot());
    if (!mounted) return;
    if (result.syncError != null) {
      _showMessage(result.syncError!);
    }
  }

  Future<void> _reconcileFromCloud({bool silent = false}) async {
    try {
      final reconciled =
          await _syncStore.reconcileWithCloud(_currentSnapshot());
      if (!mounted) return;
      setState(() => _applySnapshot(reconciled.snapshot));
      if (!silent && reconciled.appliedFromCloud) {
        _showMessage('クラウドの新しいデータを反映しました');
      }
    } catch (_) {
      if (!silent && mounted) {
        _showMessage('クラウド同期に失敗しました');
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _showAccountSheet() async {
    await showAccountSheet(
      context: context,
      auth: _auth,
      lastSyncedAt: _syncStore.lastSyncedAt,
      lastSyncError: _syncStore.lastSyncError,
      onSyncNow: () async {
        final result = await _syncStore.syncNow(_currentSnapshot());
        if (!mounted) return;
        setState(() {});
        if (result.syncError != null) {
          throw Exception(result.syncError!);
        }
        if (_syncStore.lastSyncError != null) {
          throw Exception(_syncStore.lastSyncError!);
        }
      },
      onSignedIn: () async {
        await _reconcileFromCloud();
        if (mounted) setState(() {});
      },
      onAccountDeleted: () async {
        _syncStore.lastSyncedAt = null;
        _syncStore.lastSyncError = null;
        if (mounted) setState(() {});
      },
      onShowTutorial: _showTutorialAgain,
    );
    if (mounted) setState(() {});
  }

  Set<String> get _selectedIds => {?_linkAnchorId};

  Set<String> get _activeCableIds => {
        for (final c in _connections)
          if (c.isActive && c.cableId != null) c.cableId!,
      };

  List<CableItem> get _spareCables {
    final spares =
        _cables.where((c) => !_activeCableIds.contains(c.id)).toList()
          ..sort((a, b) {
            final byOrder = a.sortOrder.compareTo(b.sortOrder);
            return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
          });
    return spares;
  }

  int _nextCableSortOrder() {
    if (_cables.isEmpty) return 0;
    var maxOrder = _cables.first.sortOrder;
    for (final cable in _cables.skip(1)) {
      if (cable.sortOrder > maxOrder) maxOrder = cable.sortOrder;
    }
    return maxOrder + 1;
  }

  Future<void> _commitMapCableOrder(List<String> orderedMapIds) async {
    if (orderedMapIds.isEmpty) return;

    final mapIdSet = orderedMapIds.toSet();
    final sorted = List<CableItem>.from(_cables)
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });

    final byId = {for (final c in _cables) c.id: c};
    var mapIter = 0;
    final reordered = <CableItem>[
      for (final cable in sorted)
        if (mapIdSet.contains(cable.id))
          byId[orderedMapIds[mapIter++]]!
        else
          cable,
    ];

    final sameOrder = [
      for (var i = 0; i < reordered.length; i++)
        reordered[i].id == sorted[i].id,
    ].every((v) => v);
    if (sameOrder) return;

    setState(() {
      _cables
        ..clear()
        ..addAll([
          for (var i = 0; i < reordered.length; i++)
            reordered[i].copyWith(sortOrder: i),
        ]);
    });
    await _persistInventory();
  }

  bool _itemHasConnections(String id) {
    return _connections.any(
      (c) =>
          c.isActive &&
          (c.cableId == id ||
              c.leftDeviceId == id ||
              c.rightDeviceId == id),
    );
  }

  Set<String> get _highlightedConnectionIds {
    final focused = _focusedItemId;
    if (focused != null) {
      return {
        for (final c in _connections)
          if (c.isActive &&
              (c.cableId == focused ||
                  c.leftDeviceId == focused ||
                  c.rightDeviceId == focused))
            c.id,
      };
    }
    return {
      ?_highlightedConnectionId,
    };
  }

  String _labelOf(String id) {
    final device = _devices.where((d) => d.id == id).firstOrNull;
    if (device != null) return device.displayName;
    final cable = _cables.where((c) => c.id == id).firstOrNull;
    if (cable != null) return cable.displayName;
    return '項目';
  }

  /// 操作中だけ出す。平時はマップを優先して非表示。
  String? get _activeHint {
    if (_linkAnchorId != null) {
      return '${_labelOf(_linkAnchorId!)} を選択中 → 接続先をタップ';
    }
    if (_focusedItemId != null || _highlightedConnectionId != null) {
      return '線を表示中。線上の × で切断、ほかをタップで解除';
    }
    return null;
  }

  void _clearHighlight() {
    _focusedItemId = null;
    _highlightedConnectionId = null;
  }

  void _clearInteraction() {
    _linkAnchorId = null;
    _clearHighlight();
  }

  void _onClearBackground() {
    if (_linkAnchorId == null &&
        _focusedItemId == null &&
        _highlightedConnectionId == null) {
      return;
    }
    setState(_clearInteraction);
  }

  void _onSelectSegment(SelectedSegment segment) {
    setState(() {
      _linkAnchorId = null;
      _focusedItemId = null;
      _highlightedConnectionId =
          _highlightedConnectionId == segment.connectionId
              ? null
              : segment.connectionId;
    });
  }

  String _connectionTitle(ConnectionLink link) {
    final left =
        link.leftDeviceId != null ? _labelOf(link.leftDeviceId!) : '—';
    final right =
        link.rightDeviceId != null ? _labelOf(link.rightDeviceId!) : '—';
    if (link.cableId != null) {
      return '$left — ${_labelOf(link.cableId!)} — $right';
    }
    return '$left ⇄ $right';
  }

  Future<void> _onAmbiguousSegments(List<SelectedSegment> segments) async {
    if (segments.isEmpty) return;
    if (segments.length == 1) {
      _onSelectSegment(segments.first);
      return;
    }

    final options = <ConnectionPickOption>[];
    for (final segment in segments) {
      final link =
          _connections.where((c) => c.id == segment.connectionId).firstOrNull;
      if (link == null) continue;
      options.add(
        ConnectionPickOption(
          segment: segment,
          title: _connectionTitle(link),
          subtitle: segment.side == ConnectionSide.left
              ? '出力側の線を選ぶ'
              : '入力側の線を選ぶ',
        ),
      );
    }
    if (options.isEmpty) return;
    if (options.length == 1) {
      _onSelectSegment(options.first.segment);
      return;
    }

    final picked = await showConnectionPickSheet(
      context: context,
      options: options,
    );
    if (picked == null || !mounted) return;
    _onSelectSegment(picked);
  }

  void _onDisconnectSegment(SelectedSegment segment) {
    setState(() {
      final index =
          _connections.indexWhere((c) => c.id == segment.connectionId);
      if (index < 0) {
        _clearHighlight();
        return;
      }

      final current = _connections[index];
      if (current.isDirect) {
        _connections.removeAt(index);
      } else {
        final updated = segment.side == ConnectionSide.left
            ? current.copyWith(clearLeft: true)
            : current.copyWith(clearRight: true);

        if (!updated.isActive) {
          _connections.removeAt(index);
        } else {
          _connections[index] = updated;
        }
      }

      final focused = _focusedItemId;
      if (focused != null && !_itemHasConnections(focused)) {
        _focusedItemId = null;
      }
      if (_highlightedConnectionId == segment.connectionId) {
        final still = _connections.any(
          (c) => c.id == segment.connectionId && c.isActive,
        );
        if (!still) _highlightedConnectionId = null;
      }
    });
    _persistInventory();
  }

  String _nextConnectionId() {
    var max = 0;
    for (final c in _connections) {
      final n = int.tryParse(c.id.replaceFirst(RegExp(r'^l'), ''));
      if (n != null && n > max) max = n;
    }
    return 'l${max + 1}';
  }

  ConnectionLink? _activeLinkForCable(String cableId) {
    return _connections
        .where((c) => c.cableId == cableId && c.isActive)
        .firstOrNull;
  }

  /// ケーブルに空き端があるか（未配置含む）
  bool _cableHasFreeEnd(String cableId) {
    final link = _activeLinkForCable(cableId);
    if (link == null) return true;
    return !link.hasLeft || !link.hasRight;
  }

  /// 戻り値: 作成/更新した接続ID。既に同じ接続ならそのID。失敗は null。
  String? _addOrUpdateCableLink({
    required String cableId,
    String? leftDeviceId,
    String? rightDeviceId,
  }) {
    final index = _connections.indexWhere(
      (c) => c.cableId == cableId && c.isActive,
    );
    if (index >= 0) {
      var next = _connections[index];
      if (leftDeviceId != null) {
        if (next.leftDeviceId == leftDeviceId) {
          // already linked
        } else if (next.leftDeviceId == null) {
          next = next.copyWith(leftDeviceId: leftDeviceId);
        } else {
          return null; // 出力側は別デバイスで使用中
        }
      }
      if (rightDeviceId != null) {
        if (next.rightDeviceId == rightDeviceId) {
          // already linked
        } else if (next.rightDeviceId == null) {
          next = next.copyWith(rightDeviceId: rightDeviceId);
        } else {
          return null; // 入力側は別デバイスで使用中
        }
      }
      _connections[index] = next;
      return next.id;
    }

    final id = _nextConnectionId();
    _connections.add(
      ConnectionLink(
        id: id,
        leftDeviceId: leftDeviceId,
        cableId: cableId,
        rightDeviceId: rightDeviceId,
      ),
    );
    return id;
  }

  String? _addDirectLink(String leftId, String rightId) {
    final existing = _connections
        .where(
          (c) =>
              c.isDirect &&
              c.isActive &&
              c.leftDeviceId == leftId &&
              c.rightDeviceId == rightId,
        )
        .firstOrNull;
    if (existing != null) return existing.id;
    final id = _nextConnectionId();
    _connections.add(
      ConnectionLink(
        id: id,
        leftDeviceId: leftId,
        rightDeviceId: rightId,
      ),
    );
    return id;
  }

  /// 2点タップで接続。成功時は linkId、失敗時は error。
  ({String? linkId, String? error}) _attemptLink(String a, String b) {
    final aDevice = _devices.where((d) => d.id == a).firstOrNull;
    final bDevice = _devices.where((d) => d.id == b).firstOrNull;
    final aCable = _cables.where((c) => c.id == a).firstOrNull;
    final bCable = _cables.where((c) => c.id == b).firstOrNull;

    if (aDevice != null && bDevice != null) {
      final left = aDevice.ioRole.isLeftColumn
          ? aDevice
          : (bDevice.ioRole.isLeftColumn ? bDevice : null);
      final right = aDevice.ioRole.isRightColumn
          ? aDevice
          : (bDevice.ioRole.isRightColumn ? bDevice : null);
      if (left != null && right != null && left.id != right.id) {
        return (linkId: _addDirectLink(left.id, right.id), error: null);
      }
      if (aDevice.ioRole.isLeftColumn && bDevice.ioRole.isLeftColumn) {
        return (
          linkId: null,
          error: 'どちらも出力側です。入力側のデバイスを選んでください',
        );
      }
      if (aDevice.ioRole.isRightColumn && bDevice.ioRole.isRightColumn) {
        return (
          linkId: null,
          error: 'どちらも入力側です。出力側のデバイスを選んでください',
        );
      }
      return (linkId: null, error: 'この組み合わせでは接続できません');
    }

    if (aCable != null && bCable != null) {
      return (linkId: null, error: 'ケーブル同士は直接つなげません');
    }

    if (aCable != null && bDevice != null) {
      return _attemptCableDeviceLink(aCable, bDevice);
    }
    if (bCable != null && aDevice != null) {
      return _attemptCableDeviceLink(bCable, aDevice);
    }

    return (linkId: null, error: 'この組み合わせでは接続できません');
  }

  ({String? linkId, String? error}) _attemptCableDeviceLink(
    CableItem cable,
    DeviceItem device,
  ) {
    if (device.ioRole.isLeftColumn) {
      final linkId = _addOrUpdateCableLink(
        cableId: cable.id,
        leftDeviceId: device.id,
      );
      if (linkId != null) return (linkId: linkId, error: null);
      return (
        linkId: null,
        error: '「${cable.displayName}」の出力側はすでに別デバイスと接続中です',
      );
    }
    if (device.ioRole.isRightColumn) {
      final linkId = _addOrUpdateCableLink(
        cableId: cable.id,
        rightDeviceId: device.id,
      );
      if (linkId != null) return (linkId: linkId, error: null);
      return (
        linkId: null,
        error: '「${cable.displayName}」の入力側はすでに別デバイスと接続中です',
      );
    }
    return (linkId: null, error: 'この組み合わせでは接続できません');
  }

  void _onItemTap(String id) {
    var inventoryChanged = false;
    String? failureMessage;
    setState(() {
      // 接続の2点目
      if (_linkAnchorId != null) {
        if (_linkAnchorId == id) {
          _linkAnchorId = null;
          _clearHighlight();
          return;
        }
        final result = _attemptLink(_linkAnchorId!, id);
        if (result.linkId != null) {
          inventoryChanged = true;
          _linkAnchorId = null;
          _focusedItemId = null;
          // 今つなげる対象だけハイライト（他の線は光らせない）
          _highlightedConnectionId = result.linkId;
        } else {
          failureMessage = result.error;
        }
        return;
      }

      // 空きのあるケーブル → 接続の起点（ケーブル→入力など）
      final isCable = _cables.any((c) => c.id == id);
      if (isCable && _cableHasFreeEnd(id)) {
        _focusedItemId = null;
        _linkAnchorId = id;
        _highlightedConnectionId = _activeLinkForCable(id)?.id;
        return;
      }

      // 両端済みのケーブル / 接続済みデバイス → 線ハイライト
      if (_itemHasConnections(id)) {
        _highlightedConnectionId = null;
        _focusedItemId = _focusedItemId == id ? null : id;
        return;
      }

      // 未接続 → 接続の1点目
      _clearHighlight();
      _linkAnchorId = id;
    });
    if (inventoryChanged) {
      _persistInventory();
    }
    if (failureMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureMessage!)),
      );
    }
  }

  void _onOpenItem(String id) {
    final device = _devices.where((d) => d.id == id).firstOrNull;
    if (device != null) {
      final suggestions = buildSpecSuggestions(
        device: device,
        devices: _devices,
        cables: _cables,
        connections: _connections,
        spareCables: _spareCables,
      );
      showDeviceDetailSheet(
        context: context,
        device: device,
        suggestions: suggestions,
        onEditDevice: () => _editDevice(device),
        onDeleteDevice: () => _deleteDevice(device),
        onUseSuggestedCable: (cable) {
          var linked = false;
          String? failureMessage;
          setState(() {
            final result = _attemptLink(device.id, cable.id);
            linked = result.linkId != null;
            if (result.linkId != null) {
              _linkAnchorId = null;
              _focusedItemId = null;
              _highlightedConnectionId = result.linkId;
            } else {
              failureMessage = result.error;
              _clearHighlight();
              _linkAnchorId = cable.id;
            }
          });
          if (linked) {
            _persistInventory();
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                linked
                    ? '${cable.displayName} で接続しました'
                    : (failureMessage ??
                        '${cable.displayName} を選択中。接続先をタップ'),
              ),
            ),
          );
        },
        onAddCableForSpec: (specLabel) {
          _addCable(
            initialSpecLabel: specLabel,
            initialName: '${device.kind}用',
            linkToDeviceId: device.id,
          );
        },
      );
      return;
    }

    final cable = _cables.where((c) => c.id == id).firstOrNull;
    if (cable != null) {
      showCableDetailSheet(
        context: context,
        cable: cable,
        onEditCable: () => _editCable(cable),
        onDeleteCable: () => _deleteCable(cable),
      );
    }
  }

  void _showSpareSheet() {
    showSpareCableSheet(
      context: context,
      cables: _spareCables,
      filter: _spareFilter,
      onFilterChanged: (value) {
        setState(() => _spareFilter = value);
      },
      selectedId: _linkAnchorId,
      onSelect: _onItemTap,
      onOpenItem: _onOpenItem,
    );
  }

  void _focusCableFromSearch(String cableId) {
    setState(() {
      _linkAnchorId = null;
      _highlightedConnectionId = null;
      _focusedItemId = cableId;
    });
  }

  void _showCableSearch() {
    showCableSearchSheet(
      context: context,
      cables: List<CableItem>.from(_cables),
      activeCableIds: _activeCableIds,
      connectionLabelOf: (cableId) {
        final link = _activeLinkForCable(cableId);
        if (link == null) return '';
        return _connectionTitle(link);
      },
      onSelectInUse: _focusCableFromSearch,
      onSelectSpare: _onItemTap,
      onOpenItem: _onOpenItem,
    );
  }

  String _nextCableId() {
    var n = _cables.length + 1;
    while (_cables.any((c) => c.id == 'c$n')) {
      n++;
    }
    return 'c$n';
  }

  String _nextDeviceId() {
    var n = _devices.length + 1;
    while (_devices.any((d) => d.id == 'd$n')) {
      n++;
    }
    return 'd$n';
  }

  Future<void> _addCable({
    String? initialSpecLabel,
    String? initialName,
    String? linkToDeviceId,
  }) async {
    final cable = await showAddCableSheet(
      context: context,
      nextId: _nextCableId,
      initialSpecLabel: initialSpecLabel,
      initialName: initialName,
    );
    if (cable == null || !mounted) return;

    var linked = false;
    String? failureMessage;
    final saved = cable.copyWith(sortOrder: _nextCableSortOrder());
    setState(() {
      _cables.add(saved);
      if (linkToDeviceId != null) {
        final result = _attemptLink(linkToDeviceId, saved.id);
        linked = result.linkId != null;
        if (result.linkId != null) {
          _linkAnchorId = null;
          _focusedItemId = null;
          _highlightedConnectionId = result.linkId;
        } else {
          failureMessage = result.error;
          _clearHighlight();
          _linkAnchorId = saved.id;
        }
      }
    });
    await _persistInventory();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          linked
              ? '${saved.displayName} を追加して接続しました'
              : failureMessage != null
                  ? '${saved.displayName} を追加しました（$failureMessage）'
                  : '${saved.displayName} を追加しました',
        ),
      ),
    );
  }

  Future<void> _addDevice() async {
    final device = await showAddDeviceSheet(
      context: context,
      nextId: _nextDeviceId,
    );
    if (device == null || !mounted) return;
    setState(() => _devices.add(device));
    await _persistInventory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${device.displayName} を追加しました')),
    );
  }

  Future<void> _deleteDevice(DeviceItem device) async {
    setState(() {
      _devices.removeWhere((d) => d.id == device.id);
      _connections.removeWhere(
        (c) => c.leftDeviceId == device.id || c.rightDeviceId == device.id,
      );
      if (_linkAnchorId == device.id) _linkAnchorId = null;
      if (_focusedItemId == device.id) _focusedItemId = null;
      _highlightedConnectionId = null;
    });
    await ItemPhotoStore().deleteLocal(device.photoPath);
    await ItemPhotoStore().deleteLocalForItem(device.id);
    await _persistInventory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${device.displayName} を削除しました')),
    );
  }

  Future<void> _editDevice(DeviceItem device) async {
    final updated = await showAddDeviceSheet(
      context: context,
      nextId: () => device.id,
      existing: device,
    );
    if (updated == null || !mounted) return;

    final columnChanged =
        device.ioRole.isLeftColumn != updated.ioRole.isLeftColumn;
    var clearedLinks = 0;
    setState(() {
      final index = _devices.indexWhere((d) => d.id == device.id);
      if (index >= 0) {
        _devices[index] = updated;
      }
      if (columnChanged) {
        clearedLinks = _connections
            .where(
              (c) =>
                  c.leftDeviceId == device.id || c.rightDeviceId == device.id,
            )
            .length;
        _connections.removeWhere(
          (c) => c.leftDeviceId == device.id || c.rightDeviceId == device.id,
        );
        if (_linkAnchorId == device.id) _linkAnchorId = null;
        if (_focusedItemId == device.id) _focusedItemId = null;
        _highlightedConnectionId = null;
      }
    });
    await _persistInventory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          clearedLinks > 0
              ? '${updated.name} を更新しました（列変更のため接続を$clearedLinks件解除）'
              : '${updated.name} を更新しました',
        ),
      ),
    );
  }

  Future<void> _editCable(CableItem cable) async {
    final updated = await showAddCableSheet(
      context: context,
      nextId: () => cable.id,
      existing: cable,
    );
    if (updated == null || !mounted) return;
    setState(() {
      final index = _cables.indexWhere((c) => c.id == cable.id);
      if (index >= 0) {
        _cables[index] = updated;
      }
    });
    await _persistInventory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${updated.name} を更新しました')),
    );
  }

  Future<void> _deleteCable(CableItem cable) async {
    setState(() {
      _cables.removeWhere((c) => c.id == cable.id);
      _connections.removeWhere((c) => c.cableId == cable.id);
      if (_linkAnchorId == cable.id) _linkAnchorId = null;
      if (_focusedItemId == cable.id) _focusedItemId = null;
      _highlightedConnectionId = null;
    });
    await ItemPhotoStore().deleteLocal(cable.photoPath);
    await ItemPhotoStore().deleteLocalForItem(cable.id);
    await _persistInventory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${cable.displayName} を削除しました')),
    );
  }

  Future<void> _showAddSheet() async {
    final kind = await showPlugMapPanel<_AddKind>(
      context: context,
      builder: (sheetContext) {
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.9;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '新規追加',
                    style: PlugMapTextStyles.sheetTitle,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '追加した項目はすぐマップや余りに反映されます。',
                    style: TextStyle(color: PlugMapColors.slate),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cable_rounded),
                    title: const Text('ケーブルを追加'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onTap: () => Navigator.pop(sheetContext, _AddKind.cable),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.devices_other_rounded),
                    title: const Text('デバイスを追加'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onTap: () => Navigator.pop(sheetContext, _AddKind.device),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (kind == null || !mounted) return;
    switch (kind) {
      case _AddKind.cable:
        await _addCable();
      case _AddKind.device:
        await _addDevice();
    }
  }

  /// マップ上の実質行数（多い列基準）。これを超えたら余りはボタン表示。
  static const _spareButtonRowThreshold = 6;

  int get _mapOccupancyRows {
    final involved = {
      for (final c in _connections) ...[
        if (c.leftDeviceId != null) c.leftDeviceId!,
        if (c.rightDeviceId != null) c.rightDeviceId!,
      ],
      ..._selectedIds,
    };
    final left = _devices
        .where((d) => d.ioRole.isLeftColumn && involved.contains(d.id))
        .length;
    final right = _devices
        .where((d) => d.ioRole.isRightColumn && involved.contains(d.id))
        .length;
    final cables = {
      for (final c in _connections)
        if (c.isActive && c.cableId != null) c.cableId!,
      ..._selectedIds.intersection(_cables.map((c) => c.id).toSet()),
    }.length;
    // 「ほか」チップ分も少し加算
    final leftPool = _devices
        .where((d) => d.ioRole.isLeftColumn && !involved.contains(d.id))
        .length;
    final rightPool = _devices
        .where((d) => d.ioRole.isRightColumn && !involved.contains(d.id))
        .length;
    final leftRows = left + (leftPool > 0 ? 1 : 0);
    final rightRows = right + (rightPool > 0 ? 1 : 0);
    return [leftRows, cables, rightRows].reduce((a, b) => a > b ? a : b);
  }

  Widget _spareButton(int spareCount) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: _showSpareSheet,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '余り',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: PlugMapColors.tealSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$spareCount',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: PlugMapColors.teal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerAccountButton() {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final signedIn = _auth.isSignedIn;
        final avatarUrl = _auth.avatarUrl;
        return IconButton(
          onPressed: _showAccountSheet,
          tooltip: signedIn ? 'アカウント（ログイン中）' : 'アカウント',
          icon: signedIn
              ? CircleAvatar(
                  radius: 14,
                  backgroundColor: PlugMapColors.tealSoft,
                  backgroundImage:
                      avatarUrl != null ? NetworkImage(avatarUrl) : null,
                  child: avatarUrl == null
                      ? Text(
                          _auth.avatarInitials,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: PlugMapColors.teal,
                          ),
                        )
                      : null,
                )
              : const Icon(Icons.person_outline_rounded),
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final spareCount = _spareCables.length;
    final wide = isPlugMapWide(context);
    final useSpareButton =
        !wide && _mapOccupancyRows >= _spareButtonRowThreshold;
    final hint = _activeHint;

    Widget buildMap({required bool expand}) {
      return ConnectionMap(
        expand: expand,
        devices: _devices,
        cables: _cables,
        connections: _connections,
        selectedIds: _selectedIds,
        focusedItemId: _focusedItemId,
        highlightedConnectionIds: _highlightedConnectionIds,
        onSelect: _onItemTap,
        onOpenItem: _onOpenItem,
        onSelectSegment: _onSelectSegment,
        onDisconnectSegment: _onDisconnectSegment,
        onClearHighlight: _onClearBackground,
        onAmbiguousSegments: _onAmbiguousSegments,
        onCommitMapCableOrder: _commitMapCableOrder,
      );
    }

    final sparePane = SpareSection(
      cables: _spareCables,
      filter: _spareFilter,
      onFilterChanged: (value) {
        setState(() => _spareFilter = value);
      },
      selectedId: _linkAnchorId,
      onSelect: _onItemTap,
      onOpenItem: _onOpenItem,
    );

    return Scaffold(
      // シート／キーボードはシート側で処理。ホーム本体の縮みによる overflow を防ぐ。
      resizeToAvoidBottomInset: false,
      body: GestureDetector(
        onTap: _onClearBackground,
        behavior: HitTestBehavior.deferToChild,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFE8F5F4),
                PlugMapColors.paper,
                Color(0xFFF2F6F8),
              ],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(wide ? 24 : 20, 8, wide ? 20 : 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Text(
                        'PlugMap',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (useSpareButton) ...[
                        const SizedBox(width: 10),
                        _spareButton(spareCount),
                      ],
                      const Spacer(),
                      IconButton(
                        onPressed: _showCableSearch,
                        tooltip: 'ケーブルを検索',
                        icon: const Icon(Icons.search_rounded),
                      ),
                      _headerAccountButton(),
                      IconButton.filledTonal(
                        onPressed: _showAddSheet,
                        tooltip: '追加',
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: _onClearBackground,
                      behavior: HitTestBehavior.opaque,
                      child: Text(
                        hint,
                        style: const TextStyle(
                          color: PlugMapColors.slate,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (wide)
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: buildMap(expand: true)),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: plugMapSparePaneWidth,
                            child: SingleChildScrollView(child: sparePane),
                          ),
                        ],
                      ),
                    )
                  else if (useSpareButton)
                    Expanded(child: buildMap(expand: true))
                  else ...[
                    Flexible(
                      flex: 3,
                      child: SingleChildScrollView(
                        child: buildMap(expand: false),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(child: sparePane),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _AddKind { cable, device }
