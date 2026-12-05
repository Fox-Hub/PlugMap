import 'package:flutter/widgets.dart';

/// Material medium 以上（横向きタブレット想定）。
const double plugMapWideBreakpoint = 840;

/// 右サイドパネルの固定幅。
const double plugMapSidePanelWidth = 380;

/// 余りペインの固定幅（ホーム二ペイン用）。
const double plugMapSparePaneWidth = 340;

bool isPlugMapWide(BuildContext context) {
  return MediaQuery.sizeOf(context).width >= plugMapWideBreakpoint;
}
