import '../models/inventory.dart';
import 'cloud_inventory_repository.dart';
import 'inventory_store.dart';
import 'supabase_config.dart';
import 'sync_decision.dart';
import '../auth/auth_controller.dart';

class InventorySaveResult {
  const InventorySaveResult({
    required this.snapshot,
    this.syncAttempted = false,
    this.synced = false,
    this.syncError,
  });

  final InventorySnapshot snapshot;
  final bool syncAttempted;
  final bool synced;
  final String? syncError;
}

class InventoryBootstrapResult {
  const InventoryBootstrapResult({
    required this.snapshot,
    this.recoveredFromCorruption = false,
    this.appliedFromCloud = false,
    this.syncError,
  });

  final InventorySnapshot snapshot;
  final bool recoveredFromCorruption;
  final bool appliedFromCloud;
  final String? syncError;
}

/// ローカル保存を正とし、ログイン中のみクラウドへ自動同期する。
class SyncInventoryStore {
  SyncInventoryStore({
    required this.local,
    required this.auth,
    this._cloud,
  });

  final InventoryStore local;
  final AuthController auth;
  final CloudInventoryRepository? _cloud;

  DateTime? lastSyncedAt;
  String? lastSyncError;

  CloudInventoryRepository? get _repo {
    if (_cloud != null) return _cloud;
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return null;
    return CloudInventoryRepository(client);
  }

  Future<InventoryBootstrapResult> loadAndMaybeSync() async {
    final loaded = await local.loadOrSeed();
    var snapshot = loaded.snapshot;

    if (!auth.isSignedIn) {
      return InventoryBootstrapResult(
        snapshot: snapshot,
        recoveredFromCorruption: loaded.recoveredFromCorruption,
      );
    }

    try {
      final reconciled = await reconcileWithCloud(snapshot);
      return InventoryBootstrapResult(
        snapshot: reconciled.snapshot,
        recoveredFromCorruption: loaded.recoveredFromCorruption,
        appliedFromCloud: reconciled.appliedFromCloud,
      );
    } catch (e) {
      lastSyncError = e.toString();
      return InventoryBootstrapResult(
        snapshot: snapshot,
        recoveredFromCorruption: loaded.recoveredFromCorruption,
        syncError: 'クラウド同期に失敗しました。端末内データを表示しています。',
      );
    }
  }

  Future<({InventorySnapshot snapshot, bool appliedFromCloud})>
      reconcileWithCloud(InventorySnapshot localSnapshot) async {
    final userId = auth.user?.id;
    final repo = _repo;
    if (userId == null || repo == null) {
      return (snapshot: localSnapshot, appliedFromCloud: false);
    }

    final remote = await repo.fetch(userId);
    if (remote == null) {
      final stamped = _stamp(localSnapshot);
      await local.save(stamped);
      await repo.upsert(
        userId: userId,
        snapshot: stamped,
        updatedAt: stamped.updatedAt!,
      );
      lastSyncedAt = stamped.updatedAt;
      lastSyncError = null;
      return (snapshot: stamped, appliedFromCloud: false);
    }

    final winner = decideSyncWinner(
      localUpdatedAt: localSnapshot.updatedAt,
      cloudUpdatedAt: remote.updatedAt,
    );

    if (winner == SyncWinner.cloud) {
      await local.save(remote.snapshot);
      lastSyncedAt = remote.updatedAt;
      lastSyncError = null;
      return (snapshot: remote.snapshot, appliedFromCloud: true);
    }

    final stamped = _stamp(localSnapshot);
    await local.save(stamped);
    await repo.upsert(
      userId: userId,
      snapshot: stamped,
      updatedAt: stamped.updatedAt!,
    );
    lastSyncedAt = stamped.updatedAt;
    lastSyncError = null;
    return (snapshot: stamped, appliedFromCloud: false);
  }

  Future<InventorySaveResult> save(InventorySnapshot snapshot) async {
    final stamped = _stamp(snapshot);
    await local.save(stamped);

    if (!auth.isSignedIn) {
      return InventorySaveResult(snapshot: stamped);
    }

    final userId = auth.user?.id;
    final repo = _repo;
    if (userId == null || repo == null) {
      return InventorySaveResult(snapshot: stamped);
    }

    try {
      await repo.upsert(
        userId: userId,
        snapshot: stamped,
        updatedAt: stamped.updatedAt!,
      );
      lastSyncedAt = stamped.updatedAt;
      lastSyncError = null;
      return InventorySaveResult(
        snapshot: stamped,
        syncAttempted: true,
        synced: true,
      );
    } catch (e) {
      lastSyncError = e.toString();
      final detail = e.toString();
      final permission = detail.toLowerCase().contains('permission denied');
      return InventorySaveResult(
        snapshot: stamped,
        syncAttempted: true,
        synced: false,
        syncError: permission
            ? '端末には保存済みです。クラウドテーブルの権限が不足しています。'
                'Supabase で migrations/001〜007 を実行してください。'
            : '端末には保存済みです。同期は後で再試行されます。\n$detail',
      );
    }
  }

  Future<InventorySaveResult> syncNow(InventorySnapshot snapshot) {
    return save(snapshot);
  }

  InventorySnapshot _stamp(InventorySnapshot snapshot) {
    return snapshot.copyWith(updatedAt: DateTime.now().toUtc());
  }
}
