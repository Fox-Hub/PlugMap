import 'package:flutter/material.dart';

import '../data/device_kinds.dart';
import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';

class DeviceKindPick {
  const DeviceKindPick.preset(this.option) : customLabel = null;
  const DeviceKindPick.custom(this.customLabel) : option = null;

  final DeviceKindOption? option;
  final String? customLabel;

  bool get isCustom => option == null;

  String get label => option?.label ?? customLabel!;

  DeviceIoRole get defaultRole =>
      option?.defaultRole ?? DeviceIoRole.output;
}

Future<DeviceKindPick?> showDeviceKindPicker({
  required BuildContext context,
  String? selectedLabel,
}) {
  return showPlugMapPanel<DeviceKindPick>(
    context: context,
    builder: (context) => _DeviceKindPickerSheet(
      selectedLabel: selectedLabel,
    ),
  );
}

class _DeviceKindPickerSheet extends StatefulWidget {
  const _DeviceKindPickerSheet({this.selectedLabel});

  final String? selectedLabel;

  @override
  State<_DeviceKindPickerSheet> createState() => _DeviceKindPickerSheetState();
}

class _DeviceKindPickerSheetState extends State<_DeviceKindPickerSheet> {
  final _customController = TextEditingController();
  bool _showCustom = false;
  DeviceIoRole? _filterRole;

  @override
  void initState() {
    super.initState();
    final selected = widget.selectedLabel;
    if (selected != null && findDeviceKindByLabel(selected) == null) {
      _showCustom = true;
      _customController.text = selected;
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  List<DeviceKindOption> get _kinds {
    final filter = _filterRole;
    if (filter == null) return popularDeviceKinds;
    return popularDeviceKinds
        .where((k) => k.defaultRole == filter)
        .toList();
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
                    '種類を選ぶ',
                    style: PlugMapTextStyles.sheetTitle,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '選ぶと役割の初期値も入ります。あとから変えられます。',
                    style: TextStyle(color: PlugMapColors.slate),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: const Text('全部'),
                            selected: _filterRole == null,
                            onSelected: (_) {
                              setState(() {
                                _filterRole = null;
                                _showCustom = false;
                              });
                            },
                          ),
                        ),
                        for (final role in DeviceIoRole.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(role.label),
                              selected: _filterRole == role,
                              onSelected: (_) {
                                setState(() {
                                  _filterRole = role;
                                  _showCustom = false;
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final option in _kinds)
                          _KindOptionTile(
                            option: option,
                            selected: !_showCustom &&
                                option.label == widget.selectedLabel,
                            onTap: () {
                              Navigator.pop(
                                context,
                                DeviceKindPick.preset(option),
                              );
                            },
                          ),
                        const SizedBox(height: 4),
                        TextButton.icon(
                          onPressed: () {
                            setState(() => _showCustom = !_showCustom);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('一覧にない種類を入力'),
                        ),
                        if (_showCustom) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _customController,
                            autofocus: true,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: '種類',
                              hintText: '例: MIDI キーボード',
                            ),
                            onSubmitted: (value) {
                              final text = value.trim();
                              if (text.isEmpty) return;
                              Navigator.pop(
                                context,
                                DeviceKindPick.custom(text),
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
                                DeviceKindPick.custom(text),
                              );
                            },
                            child: const Text('この種類を使う'),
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

class _KindOptionTile extends StatelessWidget {
  const _KindOptionTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final DeviceKindOption option;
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
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                option.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: PlugMapColors.mist,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                option.defaultRole.label,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: PlugMapColors.slate,
                                ),
                              ),
                            ),
                          ],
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
                        const SizedBox(height: 4),
                        Text(
                          option.examples,
                          style: TextStyle(
                            color: PlugMapColors.teal.withValues(alpha: 0.95),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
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
