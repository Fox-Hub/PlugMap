import 'package:flutter/material.dart';

import '../data/cable_specs.dart';
import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';

/// 規格ピッカーの結果。preset か カスタム入力。
class CableSpecPick {
  const CableSpecPick.preset(this.option) : customLabel = null;
  const CableSpecPick.custom(this.customLabel) : option = null;

  final CableSpecOption? option;
  final String? customLabel;

  bool get isCustom => option == null;

  String get label => option?.label ?? customLabel!;

  CableCategory get category =>
      option?.category ?? CableCategory.other;
}

Future<CableSpecPick?> showCableSpecPicker({
  required BuildContext context,
  CableCategory? preferCategory,
  String? selectedLabel,
}) {
  return showPlugMapPanel<CableSpecPick>(
    context: context,
    builder: (context) {
      return _CableSpecPickerSheet(
        preferCategory: preferCategory,
        selectedLabel: selectedLabel,
      );
    },
  );
}

class _CableSpecPickerSheet extends StatefulWidget {
  const _CableSpecPickerSheet({
    this.preferCategory,
    this.selectedLabel,
  });

  final CableCategory? preferCategory;
  final String? selectedLabel;

  @override
  State<_CableSpecPickerSheet> createState() => _CableSpecPickerSheetState();
}

class _CableSpecPickerSheetState extends State<_CableSpecPickerSheet> {
  late CableCategory _filter;
  final _customController = TextEditingController();
  bool _showCustom = false;

  @override
  void initState() {
    super.initState();
    _filter = widget.preferCategory ?? CableCategory.all;
    final selected = widget.selectedLabel;
    if (selected != null && findCableSpecByLabel(selected) == null) {
      _showCustom = true;
      _customController.text = selected;
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  List<CableSpecOption> get _specs {
    if (_filter == CableCategory.all) return popularCableSpecs;
    return cableSpecsForCategory(_filter);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = plugMapSheetHeight(constraints, screenHeight);
          return SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '規格を選ぶ',
                    style: PlugMapTextStyles.sheetTitle,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'よく使う順。端子の形と短い説明つきです。',
                    style: TextStyle(color: PlugMapColors.slate),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final category in [
                          CableCategory.all,
                          ..._filterCategories,
                        ]) ...[
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(category.label),
                              selected: _filter == category,
                              onSelected: (_) {
                                setState(() {
                                  _filter = category;
                                  _showCustom = false;
                                });
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final option in _specs)
                          _SpecOptionTile(
                            option: option,
                            selected: !_showCustom &&
                                option.label == widget.selectedLabel,
                            onTap: () {
                              Navigator.pop(
                                context,
                                CableSpecPick.preset(option),
                              );
                            },
                          ),
                        const SizedBox(height: 4),
                        TextButton.icon(
                          onPressed: () {
                            setState(() => _showCustom = !_showCustom);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('一覧にない規格を入力'),
                        ),
                        if (_showCustom) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _customController,
                            autofocus: true,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: '規格',
                              hintText: '例: USB-C ↔ MagSafe',
                            ),
                            onSubmitted: (value) {
                              final text = value.trim();
                              if (text.isEmpty) return;
                              Navigator.pop(
                                context,
                                CableSpecPick.custom(text),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () {
                              final text = _customController.text.trim();
                              if (text.isEmpty) return;
                              Navigator.pop(
                                context,
                                CableSpecPick.custom(text),
                              );
                            },
                            child: const Text('この規格を使う'),
                          ),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

const _filterCategories = <CableCategory>[
  CableCategory.usb,
  CableCategory.hdmi,
  CableCategory.display,
  CableCategory.audio,
  CableCategory.power,
];

class _SpecOptionTile extends StatelessWidget {
  const _SpecOptionTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final CableSpecOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? PlugMapColors.tealSoft : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? PlugMapColors.teal.withValues(alpha: 0.45)
                    : PlugMapColors.mist,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConnectorPairVisual(
                    left: option.left,
                    right: option.right,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          option.description,
                          style: const TextStyle(
                            color: PlugMapColors.slate,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          option.category.label,
                          style: TextStyle(
                            color: PlugMapColors.teal.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Padding(
                      padding: EdgeInsets.only(left: 4, top: 2),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: PlugMapColors.teal,
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 両端コネクタの簡易ビジュアル。
class ConnectorPairVisual extends StatelessWidget {
  const ConnectorPairVisual({
    super.key,
    required this.left,
    required this.right,
    this.compact = false,
  });

  final ConnectorKind left;
  final ConnectorKind right;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final box = compact ? 40.0 : 52.0;
    return SizedBox(
      width: compact ? 92 : 118,
      child: Row(
        children: [
          ConnectorGlyph(kind: left, size: box),
          Expanded(
            child: Center(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: PlugMapColors.teal,
              ),
            ),
          ),
          ConnectorGlyph(kind: right, size: box),
        ],
      ),
    );
  }
}

class ConnectorGlyph extends StatelessWidget {
  const ConnectorGlyph({
    super.key,
    required this.kind,
    this.size = 52,
  });

  final ConnectorKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PlugMapColors.mist,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(
                child: CustomPaint(
                  painter: _ConnectorPainter(kind),
                  child: const SizedBox.expand(),
                ),
              ),
              Text(
                kind.shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: size < 48 ? 7.5 : 8.5,
                  fontWeight: FontWeight.w700,
                  color: PlugMapColors.slate,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectorPainter extends CustomPainter {
  _ConnectorPainter(this.kind);

  final ConnectorKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = PlugMapColors.ink.withValues(alpha: 0.82);
    final soft = Paint()..color = PlugMapColors.ink.withValues(alpha: 0.2);
    final cx = size.width / 2;
    final cy = size.height / 2 - 2;

    switch (kind) {
      case ConnectorKind.usbC:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: 22, height: 8),
          const Radius.circular(4),
        );
        canvas.drawRRect(r, fill);
      case ConnectorKind.usbA:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: 18, height: 10),
          const Radius.circular(2),
        );
        canvas.drawRRect(r, fill);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, cy), width: 12, height: 4),
          soft,
        );
      case ConnectorKind.lightning:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: 10, height: 14),
          const Radius.circular(2),
        );
        canvas.drawRRect(r, fill);
      case ConnectorKind.microUsb:
        final path = Path()
          ..moveTo(cx - 10, cy + 3)
          ..lineTo(cx - 7, cy - 3)
          ..lineTo(cx + 7, cy - 3)
          ..lineTo(cx + 10, cy + 3)
          ..close();
        canvas.drawPath(path, fill);
      case ConnectorKind.hdmi:
        final path = Path()
          ..moveTo(cx - 12, cy - 4)
          ..lineTo(cx + 12, cy - 4)
          ..lineTo(cx + 10, cy + 4)
          ..lineTo(cx - 10, cy + 4)
          ..close();
        canvas.drawPath(path, fill);
      case ConnectorKind.displayPort:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: 20, height: 10),
          const Radius.circular(3),
        );
        canvas.drawRRect(r, fill);
        canvas.drawCircle(Offset(cx + 6, cy), 1.6, soft);
      case ConnectorKind.audio35:
        canvas.drawCircle(Offset(cx, cy), 5.5, fill);
        canvas.drawCircle(Offset(cx, cy), 2.2, soft);
      case ConnectorKind.dc:
        canvas.drawCircle(Offset(cx, cy), 6, fill);
        canvas.drawCircle(Offset(cx, cy), 2.5, soft);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, cy + 8), width: 3, height: 5),
          fill,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _ConnectorPainter oldDelegate) =>
      oldDelegate.kind != kind;
}
