import 'package:flutter/material.dart';

import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';

class ConnectionPickOption {
  const ConnectionPickOption({
    required this.segment,
    required this.title,
    required this.subtitle,
  });

  final SelectedSegment segment;
  final String title;
  final String subtitle;
}

Future<SelectedSegment?> showConnectionPickSheet({
  required BuildContext context,
  required List<ConnectionPickOption> options,
}) {
  return showPlugMapPanel<SelectedSegment>(
    context: context,
    builder: (context) {
      final wide = isPlugMapWide(context);
      final list = ListView.builder(
        shrinkWrap: !wide,
        itemCount: options.length,
        itemBuilder: (context, index) {
          final option = options[index];
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              option.segment.side == ConnectionSide.left
                  ? Icons.west_rounded
                  : Icons.east_rounded,
              color: PlugMapColors.teal,
            ),
            title: Text(
              option.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(option.subtitle),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () => Navigator.pop(context, option.segment),
          );
        },
      );

      final body = Column(
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'どの接続？',
            style: PlugMapTextStyles.sheetTitle,
          ),
          const SizedBox(height: 4),
          const Text(
            '交錯している線から選んでください',
            style: TextStyle(color: PlugMapColors.slate),
          ),
          const SizedBox(height: 12),
          if (wide)
            Expanded(child: list)
          else
            Flexible(child: list),
        ],
      );

      if (wide) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: body,
          ),
        );
      }

      final screenHeight = MediaQuery.sizeOf(context).height;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxHeight = plugMapSheetHeight(
                constraints,
                screenHeight,
                fraction: 0.75,
              );
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  child: body,
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
