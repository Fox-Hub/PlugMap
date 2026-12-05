import '../models/inventory.dart';

/// デバイス種類の候補。並びはよく使う想定順。
class DeviceKindOption {
  const DeviceKindOption({
    required this.label,
    required this.defaultRole,
    required this.description,
    required this.examples,
  });

  final String label;
  final DeviceIoRole defaultRole;
  final String description;

  /// 役割のイメージが掴みやすい具体例。
  final String examples;
}

/// よく使う種類。おすすめ規格Wikiのキーとも揃えている。
const popularDeviceKinds = <DeviceKindOption>[
  DeviceKindOption(
    label: 'PC',
    defaultRole: DeviceIoRole.output,
    description: 'ノートPC・デスクトップなど、信号の出し元になりやすい機器。',
    examples: 'MacBook / Windows PC',
  ),
  DeviceKindOption(
    label: 'スマホ',
    defaultRole: DeviceIoRole.output,
    description: '充電やデータ転送の起点になることが多い端末。',
    examples: 'iPhone / Android',
  ),
  DeviceKindOption(
    label: 'タブレット',
    defaultRole: DeviceIoRole.output,
    description: 'PC に近い使い方で、出力側に置くことが多いです。',
    examples: 'iPad / Android タブレット',
  ),
  DeviceKindOption(
    label: 'モニター',
    defaultRole: DeviceIoRole.input,
    description: '映像を受け取る側。マップでは右列に置きます。',
    examples: 'Studio Display / 液晶モニター',
  ),
  DeviceKindOption(
    label: 'テレビ',
    defaultRole: DeviceIoRole.input,
    description: 'HDMI などで映像・音声を受け取る機器。',
    examples: '液晶テレビ / プロジェクター',
  ),
  DeviceKindOption(
    label: '充電器',
    defaultRole: DeviceIoRole.input,
    description: '給電先としてつなぐアダプタ・バッテリー類。',
    examples: 'USB-C 充電器 / モバイルバッテリー',
  ),
  DeviceKindOption(
    label: 'ハブ',
    defaultRole: DeviceIoRole.io,
    description: '受けても出しても使う、中継役の機器。',
    examples: 'USB-C Hub / 映像ハブ',
  ),
  DeviceKindOption(
    label: 'ドック',
    defaultRole: DeviceIoRole.io,
    description: 'ハブに近く、PC と周辺機器の間に入ります。',
    examples: 'Thunderbolt Dock / USB-C Dock',
  ),
  DeviceKindOption(
    label: 'Webカメラ',
    defaultRole: DeviceIoRole.input,
    description: 'PC 側に映像を送り込む入力機器。',
    examples: 'Logitech C920 など',
  ),
  DeviceKindOption(
    label: 'スピーカー',
    defaultRole: DeviceIoRole.input,
    description: '音声を受け取る側の機器。',
    examples: 'USB / 3.5mm スピーカー',
  ),
  DeviceKindOption(
    label: 'ヘッドセット',
    defaultRole: DeviceIoRole.input,
    description: '音声の受け取りが主。マイク付きもここにまとめます。',
    examples: 'イヤホン / ヘッドホン',
  ),
  DeviceKindOption(
    label: '外付けSSD',
    defaultRole: DeviceIoRole.io,
    description: '接続先にも元にもなり得るストレージ。',
    examples: 'USB SSD / HDD',
  ),
  DeviceKindOption(
    label: 'ゲーム機',
    defaultRole: DeviceIoRole.output,
    description: 'テレビやモニターへ映像を出す側。',
    examples: 'Switch / PlayStation',
  ),
  DeviceKindOption(
    label: 'キャプチャ',
    defaultRole: DeviceIoRole.io,
    description: '入力を受けて別機器へ渡す中継・取り込み機器。',
    examples: 'キャプチャボード / HDMI 分配',
  ),
];

DeviceKindOption? findDeviceKindByLabel(String label) {
  return popularDeviceKinds.where((k) => k.label == label).firstOrNull;
}

String roleHelpText(DeviceIoRole role) {
  return switch (role) {
    DeviceIoRole.output => 'マップの左列。PC・スマホ・ゲーム機など、信号の出し元。',
    DeviceIoRole.input => 'マップの右列。モニター・充電器・カメラなど、受け取る側。',
    DeviceIoRole.io =>
      'マップの右列。ハブ・ドック・キャプチャなど、受けても出しても使う中継役。',
  };
}
