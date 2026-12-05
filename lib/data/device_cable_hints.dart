import 'cable_specs.dart';
import '../models/inventory.dart';

/// デバイス種別ごとの「よく使う規格」メモ（内部Wiki的な初期知識）。
class DeviceCableHint {
  const DeviceCableHint({
    required this.specLabel,
    required this.weight,
    required this.reason,
  });

  final String specLabel;
  final int weight;
  final String reason;
}

/// 画面に出すおすすめ1件。
class SpecSuggestion {
  const SpecSuggestion({
    required this.specLabel,
    required this.reason,
    required this.score,
    this.option,
    this.matchingSpares = const [],
  });

  final String specLabel;
  final String reason;
  final int score;
  final CableSpecOption? option;
  final List<CableItem> matchingSpares;
}

/// 種別 → よく使う規格（weight が大きいほど上）。
const deviceKindCableHints = <String, List<DeviceCableHint>>{
  'PC': [
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-C',
      weight: 100,
      reason: 'ノートPCでは Type-C 同士がいちばん多いです',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ HDMI',
      weight: 78,
      reason: '外部モニターへ映像を出すときに使われがちです',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ DisplayPort',
      weight: 70,
      reason: '高解像度モニター接続でよく出ます',
    ),
  ],
  'スマホ': [
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-C',
      weight: 100,
      reason: '最近のスマホ充電・データ転送の定番です',
    ),
    DeviceCableHint(
      specLabel: 'USB-C PD（充電）',
      weight: 82,
      reason: '急速充電アダプタとの組み合わせで多いです',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ Lightning',
      weight: 64,
      reason: 'Lightning 端子の機種向けです',
    ),
  ],
  'モニター': [
    DeviceCableHint(
      specLabel: 'HDMI ↔ HDMI',
      weight: 100,
      reason: 'モニター接続でいちばん一般的です',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-C',
      weight: 84,
      reason: '一台接続の USB-C モニターでよく使います',
    ),
    DeviceCableHint(
      specLabel: 'DisplayPort ↔ DisplayPort',
      weight: 76,
      reason: 'PC 直結の DisplayPort で使われがちです',
    ),
  ],
  '充電器': [
    DeviceCableHint(
      specLabel: 'USB-C PD（充電）',
      weight: 100,
      reason: 'PD 対応充電器との組み合わせが想定されます',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-C',
      weight: 88,
      reason: '充電用 Type-C ケーブルとしてよく使います',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-A',
      weight: 60,
      reason: 'USB-A ポート側の充電器向けです',
    ),
  ],
  'ハブ': [
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-C',
      weight: 100,
      reason: 'ホスト機器とのアップストリーム接続で定番です',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ HDMI',
      weight: 72,
      reason: 'ハブ経由の映像出力で使われがちです',
    ),
  ],
  'Webカメラ': [
    DeviceCableHint(
      specLabel: 'USB-A ↔ Micro-USB',
      weight: 88,
      reason: '定番 Web カメラで今も多い接続です',
    ),
    DeviceCableHint(
      specLabel: 'USB-C ↔ USB-A',
      weight: 74,
      reason: 'PC 側が Type-C のときの変換接続です',
    ),
  ],
};

const _fallbackHints = <DeviceCableHint>[
  DeviceCableHint(
    specLabel: 'USB-C ↔ USB-C',
    weight: 70,
    reason: '汎用的によく使われる規格です',
  ),
  DeviceCableHint(
    specLabel: 'USB-C ↔ USB-A',
    weight: 55,
    reason: '新旧ポートをつなぐときに候補になります',
  ),
];

List<DeviceCableHint> hintsForDeviceKind(String kind) {
  final normalized = kind.trim();
  if (normalized.isEmpty) return _fallbackHints;

  final exact = deviceKindCableHints[normalized];
  if (exact != null) return exact;

  for (final entry in deviceKindCableHints.entries) {
    if (normalized.contains(entry.key) || entry.key.contains(normalized)) {
      return entry.value;
    }
  }
  return _fallbackHints;
}

/// 種別Wiki + このデバイス/同種の接続実績からおすすめを組み立てる。
List<SpecSuggestion> buildSpecSuggestions({
  required DeviceItem device,
  required List<DeviceItem> devices,
  required List<CableItem> cables,
  required List<ConnectionLink> connections,
  required List<CableItem> spareCables,
  int limit = 4,
}) {
  final cableById = {for (final c in cables) c.id: c};
  final scores = <String, int>{};
  final reasons = <String, String>{};

  void bump(String spec, int delta, String reason) {
    if (spec.trim().isEmpty) return;
    scores[spec] = (scores[spec] ?? 0) + delta;
    // より具体的な理由を優先（実績 > Wiki）
    final current = reasons[spec];
    if (current == null || delta >= 40) {
      reasons[spec] = reason;
    }
  }

  for (final hint in hintsForDeviceKind(device.kind)) {
    bump(hint.specLabel, hint.weight, hint.reason);
  }

  for (final link in connections) {
    if (!link.isActive || link.cableId == null) continue;
    final cable = cableById[link.cableId];
    if (cable == null) continue;

    final touchesDevice = link.leftDeviceId == device.id ||
        link.rightDeviceId == device.id;
    if (touchesDevice) {
      bump(
        cable.spec,
        48,
        'このデバイスで使ったことがあります',
      );
      continue;
    }

    final left = devices.where((d) => d.id == link.leftDeviceId).firstOrNull;
    final right = devices.where((d) => d.id == link.rightDeviceId).firstOrNull;
    final sameKind = left?.kind == device.kind || right?.kind == device.kind;
    if (sameKind) {
      bump(
        cable.spec,
        28,
        '同じ種類のデバイスで使われた実績があります',
      );
    }
  }

  final ranked = scores.entries.toList()
    ..sort((a, b) {
      final byScore = b.value.compareTo(a.value);
      if (byScore != 0) return byScore;
      return a.key.compareTo(b.key);
    });

  return [
    for (final entry in ranked.take(limit))
      SpecSuggestion(
        specLabel: entry.key,
        reason: reasons[entry.key] ?? '候補のひとつです',
        score: entry.value,
        option: findCableSpecByLabel(entry.key),
        matchingSpares:
            spareCables.where((c) => c.spec == entry.key).toList(),
      ),
  ];
}
