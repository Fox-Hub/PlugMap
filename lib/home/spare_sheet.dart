import 'package:flutter/material.dart';

import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import 'spare_section.dart';

Future<void> showSpareCableSheet({
  required BuildContext context,
  required List<CableItem> cables,
  required CableCategory filter,
  required ValueChanged<CableCategory> onFilterChanged,
  required String? selectedId,
  required ValueChanged<String> onSelect,
  required ValueChanged<String> onOpenItem,
}) {
  return showPlugMapPanel<void>(
    context: context,
    builder: (context) {
      var localFilter = filter;
      Widget buildBody({ScrollController? scrollController}) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final section = SpareSection(
              cables: cables,
              filter: localFilter,
              onFilterChanged: (value) {
                localFilter = value;
                onFilterChanged(value);
                setModalState(() {});
              },
              selectedId: selectedId,
              onSelect: (id) {
                Navigator.pop(context);
                onSelect(id);
              },
              onOpenItem: onOpenItem,
            );
            if (scrollController != null) {
              return ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: [section],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [section],
            );
          },
        );
      }

      if (isPlugMapWide(context)) {
        return buildBody();
      }

      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.58,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (context, scrollController) {
            return buildBody(scrollController: scrollController);
          },
        ),
      );
    },
  );
}
