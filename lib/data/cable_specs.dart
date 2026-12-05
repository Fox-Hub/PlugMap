import '../models/inventory.dart';

/// コネクタ形状（ピッカーの簡易ビジュアル用）。
enum ConnectorKind {
  usbC,
  usbA,
  lightning,
  microUsb,
  hdmi,
  displayPort,
  audio35,
  dc,
}

extension ConnectorKindLabel on ConnectorKind {
  String get shortLabel => switch (this) {
        ConnectorKind.usbC => 'USB-C',
        ConnectorKind.usbA => 'USB-A',
        ConnectorKind.lightning => 'Lightning',
        ConnectorKind.microUsb => 'Micro-USB',
        ConnectorKind.hdmi => 'HDMI',
        ConnectorKind.displayPort => 'DP',
        ConnectorKind.audio35 => '3.5mm',
        ConnectorKind.dc => 'DC',
      };
}

/// ケーブル規格の候補。並びはだいたいの使用頻度順（上がよく使う）。
class CableSpecOption {
  const CableSpecOption({
    required this.label,
    required this.category,
    required this.description,
    required this.left,
    required this.right,
  });

  final String label;
  final CableCategory category;
  final String description;
  final ConnectorKind left;
  final ConnectorKind right;
}

/// よく使う順。USB-C 系を先頭に置く。
const popularCableSpecs = <CableSpecOption>[
  CableSpecOption(
    label: 'USB-C ↔ USB-C',
    category: CableCategory.usb,
    description: 'ノートPC・スマホ・ハブでいちばん多い両端 Type-C。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.usbC,
  ),
  CableSpecOption(
    label: 'USB-C ↔ USB-A',
    category: CableCategory.usb,
    description: '新しい機器と、従来の USB-A ポートをつなぐ定番。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.usbA,
  ),
  CableSpecOption(
    label: 'USB-C ↔ Lightning',
    category: CableCategory.usb,
    description: 'Lightning 端子の iPhone / 周辺機器向け。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.lightning,
  ),
  CableSpecOption(
    label: 'USB-C ↔ HDMI',
    category: CableCategory.hdmi,
    description: 'ノートPC からテレビやモニターへ映像を出すとき。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.hdmi,
  ),
  CableSpecOption(
    label: 'HDMI ↔ HDMI',
    category: CableCategory.hdmi,
    description: 'モニター・テレビ・ゲーム機の標準映像ケーブル。',
    left: ConnectorKind.hdmi,
    right: ConnectorKind.hdmi,
  ),
  CableSpecOption(
    label: 'USB-C ↔ DisplayPort',
    category: CableCategory.display,
    description: '高解像度モニター接続でよく使う変換系。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.displayPort,
  ),
  CableSpecOption(
    label: 'USB-A ↔ Micro-USB',
    category: CableCategory.usb,
    description: '古いスマホや周辺機器でまだ見かける規格。',
    left: ConnectorKind.usbA,
    right: ConnectorKind.microUsb,
  ),
  CableSpecOption(
    label: 'Lightning ↔ USB-A',
    category: CableCategory.usb,
    description: '従来の USB-A 充電器と Lightning 機器向け。',
    left: ConnectorKind.lightning,
    right: ConnectorKind.usbA,
  ),
  CableSpecOption(
    label: 'DisplayPort ↔ DisplayPort',
    category: CableCategory.display,
    description: 'PC と DisplayPort モニターを直結するとき。',
    left: ConnectorKind.displayPort,
    right: ConnectorKind.displayPort,
  ),
  CableSpecOption(
    label: 'HDMI ↔ DisplayPort',
    category: CableCategory.display,
    description: 'HDMI 機器と DP モニターをつなぐ変換ケーブル。',
    left: ConnectorKind.hdmi,
    right: ConnectorKind.displayPort,
  ),
  CableSpecOption(
    label: '3.5mm ↔ 3.5mm',
    category: CableCategory.audio,
    description: 'イヤホン・スピーカーのアナログ音声延長。',
    left: ConnectorKind.audio35,
    right: ConnectorKind.audio35,
  ),
  CableSpecOption(
    label: 'USB-C ↔ 3.5mm',
    category: CableCategory.audio,
    description: 'イヤホンジャックのない機器で音声を出すとき。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.audio35,
  ),
  CableSpecOption(
    label: 'USB-C PD（充電）',
    category: CableCategory.power,
    description: 'Power Delivery 対応の充電・給電用ケーブル。',
    left: ConnectorKind.usbC,
    right: ConnectorKind.usbC,
  ),
  CableSpecOption(
    label: 'DC 電源',
    category: CableCategory.power,
    description: '丸型 DC プラグの電源アダプタ用。',
    left: ConnectorKind.dc,
    right: ConnectorKind.dc,
  ),
];

List<CableSpecOption> cableSpecsForCategory(CableCategory category) {
  if (category == CableCategory.all || category == CableCategory.other) {
    return popularCableSpecs;
  }
  final matched =
      popularCableSpecs.where((s) => s.category == category).toList();
  final rest =
      popularCableSpecs.where((s) => s.category != category).toList();
  return [...matched, ...rest];
}

CableSpecOption? findCableSpecByLabel(String label) {
  return popularCableSpecs.where((s) => s.label == label).firstOrNull;
}
