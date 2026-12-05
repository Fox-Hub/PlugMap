enum CableCategory {
  all,
  usb,
  hdmi,
  display,
  audio,
  power,
  other,
}

extension CableCategoryLabel on CableCategory {
  String get label => switch (this) {
    CableCategory.all => '全部',
    CableCategory.usb => 'USB',
    CableCategory.hdmi => 'HDMI',
    CableCategory.display => 'Display',
    CableCategory.audio => 'Audio',
    CableCategory.power => '電源',
    CableCategory.other => 'その他',
  };
}

/// マップ上の配置。出力は左、入力・入出力は右。
enum DeviceIoRole {
  output,
  input,
  io,
}

extension DeviceIoRoleLabel on DeviceIoRole {
  String get label => switch (this) {
    DeviceIoRole.output => '出力',
    DeviceIoRole.input => '入力',
    DeviceIoRole.io => '入出力',
  };

  bool get isLeftColumn => this == DeviceIoRole.output;
  bool get isRightColumn =>
      this == DeviceIoRole.input || this == DeviceIoRole.io;
}

enum ConnectionSide { left, right }

class DeviceItem {
  const DeviceItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.ioRole,
    this.memo = '',
    this.photoPath,
  });

  final String id;
  final String name;
  final String kind;
  final DeviceIoRole ioRole;
  final String memo;

  /// 端末内の相対パス（例: `item_photos/d1.jpg`）。クラウドでは同キーを Storage に保存。
  final String? photoPath;

  /// 表示用。名前が空なら種類を出す。
  String get displayName {
    final trimmed = name.trim();
    return trimmed.isNotEmpty ? trimmed : kind;
  }

  DeviceItem copyWith({
    String? id,
    String? name,
    String? kind,
    DeviceIoRole? ioRole,
    String? memo,
    String? photoPath,
    bool clearPhotoPath = false,
  }) {
    return DeviceItem(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      ioRole: ioRole ?? this.ioRole,
      memo: memo ?? this.memo,
      photoPath: clearPhotoPath ? null : (photoPath ?? this.photoPath),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'ioRole': ioRole.name,
        'memo': memo,
        if (photoPath != null) 'photoPath': photoPath,
      };

  factory DeviceItem.fromJson(Map<String, dynamic> json) {
    return DeviceItem(
      id: json['id'] as String,
      name: json['name'] as String,
      kind: json['kind'] as String,
      ioRole: DeviceIoRole.values.byName(json['ioRole'] as String),
      memo: (json['memo'] as String?) ?? '',
      photoPath: json['photoPath'] as String?,
    );
  }
}

class CableItem {
  const CableItem({
    required this.id,
    required this.name,
    required this.spec,
    required this.lengthCm,
    required this.category,
    this.memo = '',
    this.photoPath,
    this.sortOrder = 0,
    this.lineColorId,
  });

  final String id;
  final String name;
  final String spec;
  final int lengthCm;
  final CableCategory category;
  final String memo;

  /// 端末内の相対パス（例: `item_photos/c1.jpg`）。クラウドでは同キーを Storage に保存。
  final String? photoPath;

  /// マップ／一覧の表示順（小さいほど上）。
  final int sortOrder;

  /// [cableLineColors] の id。null / 空は default。
  final String? lineColorId;

  /// 表示用。名前が空なら規格（それも空なら「ケーブル」）。
  String get displayName {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final specLabel = spec.trim();
    return specLabel.isNotEmpty ? specLabel : 'ケーブル';
  }

  CableItem copyWith({
    String? id,
    String? name,
    String? spec,
    int? lengthCm,
    CableCategory? category,
    String? memo,
    String? photoPath,
    bool clearPhotoPath = false,
    int? sortOrder,
    String? lineColorId,
    bool clearLineColorId = false,
  }) {
    return CableItem(
      id: id ?? this.id,
      name: name ?? this.name,
      spec: spec ?? this.spec,
      lengthCm: lengthCm ?? this.lengthCm,
      category: category ?? this.category,
      memo: memo ?? this.memo,
      photoPath: clearPhotoPath ? null : (photoPath ?? this.photoPath),
      sortOrder: sortOrder ?? this.sortOrder,
      lineColorId: clearLineColorId
          ? null
          : (lineColorId ?? this.lineColorId),
    );
  }

  String get lengthLabel => lengthCm >= 100
      ? '${(lengthCm / 100).toStringAsFixed(lengthCm % 100 == 0 ? 0 : 1)}m'
      : '${lengthCm}cm';

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'spec': spec,
        'lengthCm': lengthCm,
        'category': category.name,
        'memo': memo,
        if (photoPath != null) 'photoPath': photoPath,
        'sortOrder': sortOrder,
        if (lineColorId != null && lineColorId!.isNotEmpty)
          'lineColorId': lineColorId,
      };

  factory CableItem.fromJson(Map<String, dynamic> json) {
    return CableItem(
      id: json['id'] as String,
      name: json['name'] as String,
      spec: json['spec'] as String,
      lengthCm: json['lengthCm'] as int,
      category: CableCategory.values.byName(json['category'] as String),
      memo: (json['memo'] as String?) ?? '',
      photoPath: json['photoPath'] as String?,
      sortOrder: json['sortOrder'] as int? ?? 0,
      lineColorId: json['lineColorId'] as String?,
    );
  }
}

/// 左デバイス — (ケーブル) — 右デバイス。
/// [cableId] が null のときは一体型などの直接接続。
class ConnectionLink {
  const ConnectionLink({
    required this.id,
    this.leftDeviceId,
    this.cableId,
    this.rightDeviceId,
  });

  final String id;
  final String? leftDeviceId;
  final String? cableId;
  final String? rightDeviceId;

  bool get hasLeft => leftDeviceId != null;
  bool get hasRight => rightDeviceId != null;
  bool get isDirect => cableId == null;
  bool get isActive => hasLeft || hasRight;

  ConnectionLink copyWith({
    String? id,
    String? leftDeviceId,
    String? cableId,
    String? rightDeviceId,
    bool clearLeft = false,
    bool clearRight = false,
    bool clearCable = false,
  }) {
    return ConnectionLink(
      id: id ?? this.id,
      leftDeviceId: clearLeft ? null : (leftDeviceId ?? this.leftDeviceId),
      cableId: clearCable ? null : (cableId ?? this.cableId),
      rightDeviceId: clearRight ? null : (rightDeviceId ?? this.rightDeviceId),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'leftDeviceId': leftDeviceId,
        'cableId': cableId,
        'rightDeviceId': rightDeviceId,
      };

  factory ConnectionLink.fromJson(Map<String, dynamic> json) {
    return ConnectionLink(
      id: json['id'] as String,
      leftDeviceId: json['leftDeviceId'] as String?,
      cableId: json['cableId'] as String?,
      rightDeviceId: json['rightDeviceId'] as String?,
    );
  }
}

/// 端末に保存する在庫＋接続のスナップショット。
class InventorySnapshot {
  const InventorySnapshot({
    required this.devices,
    required this.cables,
    required this.connections,
    this.version = currentVersion,
    this.updatedAt,
  });

  static const currentVersion = 1;

  final int version;
  final List<DeviceItem> devices;
  final List<CableItem> cables;
  final List<ConnectionLink> connections;

  /// ローカル／クラウド同期の last-write-wins 用。
  final DateTime? updatedAt;

  InventorySnapshot copyWith({
    int? version,
    List<DeviceItem>? devices,
    List<CableItem>? cables,
    List<ConnectionLink>? connections,
    DateTime? updatedAt,
  }) {
    return InventorySnapshot(
      version: version ?? this.version,
      devices: devices ?? this.devices,
      cables: cables ?? this.cables,
      connections: connections ?? this.connections,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'devices': devices.map((e) => e.toJson()).toList(),
        'cables': cables.map((e) => e.toJson()).toList(),
        'connections': connections.map((e) => e.toJson()).toList(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  factory InventorySnapshot.fromJson(Map<String, dynamic> json) {
    final rawUpdated = json['updatedAt'] as String?;
    return InventorySnapshot(
      version: json['version'] as int? ?? currentVersion,
      devices: [
        for (final item in json['devices'] as List<dynamic>)
          DeviceItem.fromJson(item as Map<String, dynamic>),
      ],
      cables: _cablesFromJson(json['cables'] as List<dynamic>? ?? const []),
      connections: [
        for (final item in json['connections'] as List<dynamic>)
          ConnectionLink.fromJson(item as Map<String, dynamic>),
      ],
      updatedAt: rawUpdated == null ? null : DateTime.tryParse(rawUpdated)?.toUtc(),
    );
  }
}

List<CableItem> _cablesFromJson(List<dynamic> raw) {
  final cables = <CableItem>[
    for (var i = 0; i < raw.length; i++)
      () {
        final map = raw[i] as Map<String, dynamic>;
        final item = CableItem.fromJson(map);
        // 旧データで sortOrder が無いときは配列順を採用
        return map.containsKey('sortOrder')
            ? item
            : item.copyWith(sortOrder: i);
      }(),
  ];
  cables.sort((a, b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
  });
  return cables;
}

class SelectedSegment {
  const SelectedSegment({
    required this.connectionId,
    required this.side,
  });

  final String connectionId;
  final ConnectionSide side;

  @override
  bool operator ==(Object other) =>
      other is SelectedSegment &&
      other.connectionId == connectionId &&
      other.side == side;

  @override
  int get hashCode => Object.hash(connectionId, side);
}
