import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/inventory.dart';
import 'supabase_config.dart';

/// 端末内のアイテム写真と Supabase Storage の同期。
///
/// モデルの [photoPath] は相対キー（例: `item_photos/d1.jpg`）。
/// Storage 上は `{userId}/item_photos/d1.jpg`。
class ItemPhotoStore {
  ItemPhotoStore({
    this.documentsDirectory,
    this.client,
  });

  static const bucket = 'item-photos';
  static const relativeDir = 'item_photos';

  final Directory? documentsDirectory;
  final SupabaseClient? client;

  SupabaseClient? get _supabase => client ?? SupabaseConfig.clientOrNull;

  Future<Directory> _docsDir() async {
    return documentsDirectory ?? await getApplicationDocumentsDirectory();
  }

  Future<File> localFile(String relativePath) async {
    final docs = await _docsDir();
    return File(p.join(docs.path, relativePath));
  }

  String storageObjectPath(String userId, String relativePath) =>
      '$userId/$relativePath';

  /// 選択した画像を端末へコピーし、相対パスを返す。
  Future<String> savePickedFile({
    required String itemId,
    required String sourcePath,
  }) async {
    final ext = _normalizeExt(p.extension(sourcePath));
    final relativePath = '$relativeDir/$itemId$ext';
    final dest = await localFile(relativePath);
    await dest.parent.create(recursive: true);

    // 同じアイテムの別拡張子が残らないよう掃除
    await _deleteLocalVariants(itemId, keep: relativePath);

    await File(sourcePath).copy(dest.path);
    return relativePath;
  }

  Future<void> deleteLocal(String? relativePath) async {
    if (relativePath == null || relativePath.isEmpty) return;
    final file = await localFile(relativePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteLocalForItem(String itemId) async {
    await _deleteLocalVariants(itemId);
  }

  /// ログイン中なら、スナップショット内の写真を Storage へ upsert する。
  Future<void> syncUploads({
    required String userId,
    required InventorySnapshot snapshot,
  }) async {
    final client = _supabase;
    if (client == null) return;

    final paths = <String>{
      for (final d in snapshot.devices)
        if (d.photoPath != null && d.photoPath!.isNotEmpty) d.photoPath!,
      for (final c in snapshot.cables)
        if (c.photoPath != null && c.photoPath!.isNotEmpty) c.photoPath!,
    };

    for (final relative in paths) {
      final file = await localFile(relative);
      if (!await file.exists()) continue;
      final objectPath = storageObjectPath(userId, relative);
      final contentType = _contentTypeFor(relative);
      await client.storage.from(bucket).upload(
            objectPath,
            file,
            fileOptions: FileOptions(
              upsert: true,
              contentType: contentType,
              cacheControl: '3600',
            ),
          );
    }
  }

  /// クラウドから取得した写真のうち、端末に無いものをダウンロードする。
  Future<void> syncDownloads({
    required String userId,
    required InventorySnapshot snapshot,
  }) async {
    final client = _supabase;
    if (client == null) return;

    final paths = <String>{
      for (final d in snapshot.devices)
        if (d.photoPath != null && d.photoPath!.isNotEmpty) d.photoPath!,
      for (final c in snapshot.cables)
        if (c.photoPath != null && c.photoPath!.isNotEmpty) c.photoPath!,
    };

    for (final relative in paths) {
      final file = await localFile(relative);
      if (await file.exists()) continue;
      final objectPath = storageObjectPath(userId, relative);
      try {
        final bytes = await client.storage.from(bucket).download(objectPath);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
      } catch (_) {
        // 未アップロードや削除済みは無視（メタデータのみ残っている場合）
      }
    }
  }

  /// ユーザー配下の Storage 写真をすべて削除する（アカウント削除前に呼ぶ）。
  Future<void> deleteAllRemoteForUser(String userId) async {
    final client = _supabase;
    if (client == null) return;

    try {
      final listed = await client.storage.from(bucket).list(
            path: '$userId/$relativeDir',
          );
      if (listed.isEmpty) return;
      final toRemove = <String>[
        for (final obj in listed)
          if (obj.name.isNotEmpty)
            storageObjectPath(userId, '$relativeDir/${obj.name}'),
      ];
      if (toRemove.isEmpty) return;
      await client.storage.from(bucket).remove(toRemove);
    } catch (_) {
      // 一覧失敗時は続行（RPC 側の auth 削除は別途試行する）
    }
  }

  /// スナップショットに無い写真オブジェクトを Storage から削除する。
  Future<void> pruneOrphans({
    required String userId,
    required InventorySnapshot snapshot,
  }) async {
    final client = _supabase;
    if (client == null) return;

    final keep = <String>{
      for (final d in snapshot.devices)
        if (d.photoPath != null && d.photoPath!.isNotEmpty)
          storageObjectPath(userId, d.photoPath!),
      for (final c in snapshot.cables)
        if (c.photoPath != null && c.photoPath!.isNotEmpty)
          storageObjectPath(userId, c.photoPath!),
    };

    try {
      final listed = await client.storage.from(bucket).list(
            path: '$userId/$relativeDir',
          );
      final toRemove = <String>[];
      for (final obj in listed) {
        if (obj.name.isEmpty) continue;
        final objectPath =
            storageObjectPath(userId, '$relativeDir/${obj.name}');
        if (!keep.contains(objectPath)) {
          toRemove.add(objectPath);
        }
      }
      if (toRemove.isEmpty) return;
      await client.storage.from(bucket).remove(toRemove);
    } catch (_) {
      // list 失敗時はスキップ
    }
  }

  Future<void> _deleteLocalVariants(String itemId, {String? keep}) async {
    final docs = await _docsDir();
    final dir = Directory(p.join(docs.path, relativeDir));
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basenameWithoutExtension(entity.path);
      if (name != itemId) continue;
      final relative = '$relativeDir/${p.basename(entity.path)}';
      if (keep != null && relative == keep) continue;
      await entity.delete();
    }
  }

  String _normalizeExt(String ext) {
    final lower = ext.toLowerCase();
    if (lower == '.jpeg') return '.jpg';
    if (lower == '.heic' ||
        lower == '.heif' ||
        lower == '.png' ||
        lower == '.webp' ||
        lower == '.jpg') {
      return lower;
    }
    return '.jpg';
  }

  String _contentTypeFor(String relativePath) {
    switch (p.extension(relativePath).toLowerCase()) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.heif':
        return 'image/heif';
      default:
        return 'image/jpeg';
    }
  }
}
