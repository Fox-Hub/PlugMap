import 'package:flutter/widgets.dart';

/// Material medium 以上（横向きタブレット想定）。
const double plugMapWideBreakpoint = 840;

/// スマホとタブレットを分ける短辺の目安（Material compact）。
const double plugMapTabletShortestSide = 600;

/// 右サイドパネルの固定幅。
const double plugMapSidePanelWidth = 380;

/// 余りペインの固定幅（ホーム二ペイン用）。
const double plugMapSparePaneWidth = 340;

/// 二ペイン／右サイドパネルを使うか。
///
/// iPhone 横画面は幅だけ見ると 840 を超えることがあるため、
/// 短辺がタブレット相当のときだけ wide とみなす。
bool isPlugMapWide(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  if (size.shortestSide < plugMapTabletShortestSide) return false;
  return size.width >= plugMapWideBreakpoint;
}

/// ボトムシート等の高さ。親に有限高さがあればその範囲に収める。
double plugMapSheetHeight(
  BoxConstraints constraints,
  double screenHeight, {
  double fraction = 0.78,
  double bottomInset = 0,
}) {
  final available = (screenHeight - bottomInset).clamp(120.0, screenHeight);
  final preferred = available * fraction;
  if (!constraints.maxHeight.isFinite) return preferred;
  return constraints.maxHeight < preferred
      ? constraints.maxHeight
      : preferred;
}
