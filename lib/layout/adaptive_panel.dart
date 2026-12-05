import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'breakpoints.dart';

/// 狭い画面はボトムシート、広い画面は右サイドパネルで同じ内容を出す。
Future<T?> showPlugMapPanel<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool showDragHandle = true,
  Color backgroundColor = PlugMapColors.paper,
}) {
  if (isPlugMapWide(context)) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black38,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: backgroundColor,
            elevation: 12,
            shadowColor: Colors.black38,
            child: SafeArea(
              left: false,
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(dialogContext).bottom,
                ),
                child: SizedBox(
                  width: plugMapSidePanelWidth,
                  height: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showDragHandle)
                        const Padding(
                          padding: EdgeInsets.only(top: 10, bottom: 4),
                          child: Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0xFFCBD5E1),
                                borderRadius:
                                    BorderRadius.all(Radius.circular(999)),
                              ),
                              child: SizedBox(width: 36, height: 4),
                            ),
                          ),
                        ),
                      Expanded(child: builder(dialogContext)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    backgroundColor: backgroundColor,
    builder: (sheetContext) {
      final child = builder(sheetContext);
      // isScrollControlled: false だと高さ上限が画面の約半分になり、
      // 横画面で Column が溢れやすい。スクロールで吸収する。
      if (isScrollControlled) return child;
      return SingleChildScrollView(child: child);
    },
  );
}
