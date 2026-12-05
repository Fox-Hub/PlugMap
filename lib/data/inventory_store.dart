import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/inventory.dart';

class InventoryLoadResult {
  const InventoryLoadResult({
    required this.snapshot,
    this.recoveredFromCorruption = false,
  });

  final InventorySnapshot snapshot;
  final bool recoveredFromCorruption;
}

/// 端末内 JSON への読み書き。初回・破損時は空のスナップショットで開始する。
class InventoryStore {
  InventoryStore({this.documentsDirectory});

  static const _fileName = 'plugmap_inventory.json';

  final Directory? documentsDirectory;

  Future<File> _file() async {
    final dir = documentsDirectory ?? await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  InventorySnapshot _emptySnapshot() {
    return InventorySnapshot(
      devices: const [],
      cables: const [],
      connections: const [],
      updatedAt: DateTime.now().toUtc(),
    );
  }

  Future<InventoryLoadResult> loadOrSeed() async {
    final file = await _file();
    if (!await file.exists()) {
      final empty = _emptySnapshot();
      await save(empty);
      return InventoryLoadResult(snapshot: empty);
    }

    try {
      final raw = await file.readAsString();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return InventoryLoadResult(snapshot: InventorySnapshot.fromJson(json));
    } catch (_) {
      final empty = _emptySnapshot();
      await save(empty);
      return InventoryLoadResult(
        snapshot: empty,
        recoveredFromCorruption: true,
      );
    }
  }

  Future<void> save(InventorySnapshot snapshot) async {
    final file = await _file();
    final encoded = const JsonEncoder.withIndent('  ').convert(
      snapshot.toJson(),
    );
    await file.writeAsString(encoded);
  }
}
