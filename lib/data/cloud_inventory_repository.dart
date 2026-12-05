import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/inventory.dart';
import 'item_photo_store.dart';

class CloudInventoryRecord {
  const CloudInventoryRecord({
    required this.snapshot,
    required this.updatedAt,
  });

  final InventorySnapshot snapshot;
  final DateTime updatedAt;
}

/// Supabase 正規化テーブル（devices / cables / connections）への読み書き。
/// 同期時刻は `inventories.updated_at` を使う。
class CloudInventoryRepository {
  CloudInventoryRepository(
    this._client, {
    ItemPhotoStore? photos,
  }) : _photos = photos ?? ItemPhotoStore(client: _client);

  final SupabaseClient _client;
  final ItemPhotoStore _photos;

  static const _metaTable = 'inventories';
  static const _replaceFn = 'replace_user_inventory';

  Future<CloudInventoryRecord?> fetch(String userId) async {
    final meta = await _client
        .from(_metaTable)
        .select('updated_at')
        .eq('user_id', userId)
        .maybeSingle();
    if (meta == null) return null;

    final updatedAt = DateTime.parse(meta['updated_at'] as String).toUtc();

    final results = await Future.wait([
      _client.from('devices').select().eq('user_id', userId),
      _client.from('cables').select().eq('user_id', userId),
      _client.from('connections').select().eq('user_id', userId),
    ]);

    final devices = [
      for (final row in results[0] as List<dynamic>)
        DeviceItem(
          id: row['id'] as String,
          name: row['name'] as String,
          kind: row['kind'] as String,
          ioRole: DeviceIoRole.values.byName(row['io_role'] as String),
          memo: (row['memo'] as String?) ?? '',
          photoPath: row['photo_path'] as String?,
        ),
    ];

    final cables = [
      for (final row in results[1] as List<dynamic>)
        CableItem(
          id: row['id'] as String,
          name: row['name'] as String,
          spec: row['spec'] as String,
          lengthCm: row['length_cm'] as int,
          category: CableCategory.values.byName(row['category'] as String),
          memo: (row['memo'] as String?) ?? '',
          photoPath: row['photo_path'] as String?,
          sortOrder: (row['sort_order'] as int?) ?? 0,
          lineColorId: row['line_color_id'] as String?,
        ),
    ]..sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });

    final connections = [
      for (final row in results[2] as List<dynamic>)
        ConnectionLink(
          id: row['id'] as String,
          leftDeviceId: row['left_device_id'] as String?,
          cableId: row['cable_id'] as String?,
          rightDeviceId: row['right_device_id'] as String?,
        ),
    ];

    final snapshot = InventorySnapshot(
      devices: devices,
      cables: cables,
      connections: connections,
      updatedAt: updatedAt,
    );

    await _photos.syncDownloads(userId: userId, snapshot: snapshot);

    return CloudInventoryRecord(snapshot: snapshot, updatedAt: updatedAt);
  }

  Future<void> upsert({
    required String userId,
    required InventorySnapshot snapshot,
    required DateTime updatedAt,
  }) async {
    final sessionUserId = _client.auth.currentUser?.id;
    if (sessionUserId == null || sessionUserId != userId) {
      throw StateError('ログイン中のユーザーと同期対象が一致しません');
    }

    await _photos.syncUploads(userId: userId, snapshot: snapshot);
    await _photos.pruneOrphans(userId: userId, snapshot: snapshot);

    // 実データは RPC が auth.uid() 配下に原子的に書き換える。
    await _client.rpc(
      _replaceFn,
      params: {
        'p_devices': [
          for (final d in snapshot.devices) d.toJson(),
        ],
        'p_cables': [
          for (final c in snapshot.cables) c.toJson(),
        ],
        'p_connections': [
          for (final l in snapshot.connections) l.toJson(),
        ],
        'p_updated_at': updatedAt.toUtc().toIso8601String(),
      },
    );
  }
}
