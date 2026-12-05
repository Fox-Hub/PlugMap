import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cable_specs.dart';
import '../data/device_kinds.dart';
import '../layout/adaptive_panel.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../theme/cable_line_colors.dart';
import '../widgets/item_photo_fields.dart';
import 'cable_spec_picker.dart';
import 'device_kind_picker.dart';

Future<CableItem?> showAddCableSheet({
  required BuildContext context,
  required String Function() nextId,
  String? initialSpecLabel,
  String? initialName,
  int? initialLengthCm,
  CableItem? existing,
}) {
  return showPlugMapPanel<CableItem>(
    context: context,
    builder: (context) => _AddCableForm(
      nextId: nextId,
      initialSpecLabel: existing?.spec ?? initialSpecLabel,
      initialName: existing?.name ?? initialName,
      initialLengthCm: existing?.lengthCm ?? initialLengthCm,
      existing: existing,
    ),
  );
}

Future<DeviceItem?> showAddDeviceSheet({
  required BuildContext context,
  required String Function() nextId,
  DeviceItem? existing,
}) {
  return showPlugMapPanel<DeviceItem>(
    context: context,
    builder: (context) => _AddDeviceForm(
      nextId: nextId,
      existing: existing,
    ),
  );
}

class _AddCableForm extends StatefulWidget {
  const _AddCableForm({
    required this.nextId,
    this.initialSpecLabel,
    this.initialName,
    this.initialLengthCm,
    this.existing,
  });

  final String Function() nextId;
  final String? initialSpecLabel;
  final String? initialName;
  final int? initialLengthCm;
  final CableItem? existing;

  bool get isEditing => existing != null;

  @override
  State<_AddCableForm> createState() => _AddCableFormState();
}

const _presetLengthsCm = <int>[30, 50, 100, 150, 200, 300];

String _lengthChipLabel(int cm) {
  if (cm >= 100 && cm % 100 == 0) return '${cm ~/ 100}m';
  if (cm >= 100) return '${(cm / 100).toStringAsFixed(1)}m';
  return '${cm}cm';
}

class _AddCableFormState extends State<_AddCableForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _memoController;
  final _customLengthController = TextEditingController();
  late final String _itemId;
  late CableSpecPick _specPick;
  int _lengthCm = 100;
  bool _useCustomLength = false;
  String? _specError;
  String? _lengthError;
  String? _photoPath;
  late String _lineColorId;
  late final int _sortOrder;

  @override
  void initState() {
    super.initState();
    _itemId = widget.existing?.id ?? widget.nextId();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _memoController =
        TextEditingController(text: widget.existing?.memo ?? '');
    _photoPath = widget.existing?.photoPath;
    _lineColorId = widget.existing?.lineColorId ?? cableLineColors.first.id;
    _sortOrder = widget.existing?.sortOrder ?? 0;
    final initial = widget.initialSpecLabel;
    final matched =
        initial == null ? null : findCableSpecByLabel(initial);
    if (matched != null) {
      _specPick = CableSpecPick.preset(matched);
    } else if (initial != null && initial.trim().isNotEmpty) {
      _specPick = CableSpecPick.custom(initial.trim());
    } else {
      _specPick = CableSpecPick.preset(popularCableSpecs.first);
    }

    final length = widget.initialLengthCm ?? 100;
    if (_presetLengthsCm.contains(length)) {
      _lengthCm = length;
      _useCustomLength = false;
    } else {
      _lengthCm = length;
      _useCustomLength = true;
      _customLengthController.text = '$length';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _memoController.dispose();
    _customLengthController.dispose();
    super.dispose();
  }

  Future<void> _openSpecPicker() async {
    final picked = await showCableSpecPicker(
      context: context,
      preferCategory: _specPick.category,
      selectedLabel: _specPick.label,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _specPick = picked;
      _specError = null;
    });
  }

  int? get _resolvedLengthCm {
    if (!_useCustomLength) return _lengthCm;
    final n = int.tryParse(_customLengthController.text.trim());
    if (n == null || n <= 0) return null;
    return n;
  }

  void _submit() {
    final length = _resolvedLengthCm;
    setState(() {
      _specError = null;
      _lengthError = length == null ? '長さを選ぶか入力してください' : null;
    });
    if (!(_formKey.currentState?.validate() ?? false) || length == null) {
      return;
    }
    Navigator.pop(
      context,
      CableItem(
        id: _itemId,
        name: _nameController.text.trim(),
        spec: _specPick.label,
        lengthCm: length,
        category: _specPick.category,
        memo: _memoController.text.trim(),
        photoPath: _photoPath,
        sortOrder: _sortOrder,
        lineColorId: _lineColorId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final maxHeight =
        ((size.height - bottom) * 0.92).clamp(160.0, size.height);
    final option = _specPick.option;
    final editing = widget.isEditing;
    return SafeArea(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Text(
                  editing ? 'ケーブルを編集' : 'ケーブルを追加',
                  style: PlugMapTextStyles.sheetTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  editing
                      ? '規格・長さ・色などを変更できます。名前は任意です。'
                      : '余りケーブルに入り、接続の起点にできます。名前は任意です。',
                  style: const TextStyle(color: PlugMapColors.slate),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '名前（任意）',
                    hintText: '例: Thunderbolt',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '規格',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: PlugMapColors.slate,
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  color: PlugMapColors.mist,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: _openSpecPicker,
                    borderRadius: BorderRadius.circular(12),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _specError != null
                              ? Theme.of(context).colorScheme.error
                              : Colors.transparent,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                        child: Row(
                          children: [
                            if (option != null)
                              ConnectorPairVisual(
                                left: option.left,
                                right: option.right,
                                compact: true,
                              )
                            else
                              const ConnectorGlyph(
                                kind: ConnectorKind.usbC,
                                size: 40,
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _specPick.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    option?.description ??
                                        'カスタム規格（タップで変更）',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: PlugMapColors.slate,
                                      fontSize: 12.5,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.expand_more_rounded,
                              color: PlugMapColors.slate,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_specError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _specError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  '長さ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: PlugMapColors.slate,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cm in _presetLengthsCm)
                      ChoiceChip(
                        label: Text(_lengthChipLabel(cm)),
                        selected: !_useCustomLength && _lengthCm == cm,
                        onSelected: (_) {
                          setState(() {
                            _useCustomLength = false;
                            _lengthCm = cm;
                            _lengthError = null;
                          });
                        },
                      ),
                    ChoiceChip(
                      label: const Text('その他'),
                      selected: _useCustomLength,
                      onSelected: (_) {
                        setState(() {
                          _useCustomLength = true;
                          _lengthError = null;
                        });
                      },
                    ),
                  ],
                ),
                if (_useCustomLength) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _customLengthController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.done,
                    autofocus: true,
                    onFieldSubmitted: (_) => _submit(),
                    onChanged: (_) {
                      if (_lengthError != null) {
                        setState(() => _lengthError = null);
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: '長さ (cm)',
                      hintText: '例: 80',
                      suffixText: 'cm',
                    ),
                  ),
                ],
                if (_lengthError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _lengthError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                CableLineColorPicker(
                  selectedId: _lineColorId,
                  onChanged: (id) => setState(() => _lineColorId = id),
                ),
                const SizedBox(height: 14),
                ItemPhotoMemoFields(
                  itemId: _itemId,
                  memoController: _memoController,
                  photoPath: _photoPath,
                  onPhotoChanged: (path) => setState(() => _photoPath = path),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _submit,
                  child: Text(editing ? '保存する' : '追加する'),
                ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddDeviceForm extends StatefulWidget {
  const _AddDeviceForm({
    required this.nextId,
    this.existing,
  });

  final String Function() nextId;
  final DeviceItem? existing;

  bool get isEditing => existing != null;

  @override
  State<_AddDeviceForm> createState() => _AddDeviceFormState();
}

class _AddDeviceFormState extends State<_AddDeviceForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _memoController;
  late final String _itemId;
  late DeviceKindPick _kindPick;
  late DeviceIoRole _ioRole;
  String? _kindError;
  String? _photoPath;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _itemId = existing?.id ?? widget.nextId();
    _nameController = TextEditingController(text: existing?.name ?? '');
    _memoController = TextEditingController(text: existing?.memo ?? '');
    _photoPath = existing?.photoPath;
    if (existing != null) {
      final matched = findDeviceKindByLabel(existing.kind);
      _kindPick = matched != null
          ? DeviceKindPick.preset(matched)
          : DeviceKindPick.custom(existing.kind);
      _ioRole = existing.ioRole;
    } else {
      _kindPick = DeviceKindPick.preset(popularDeviceKinds.first);
      _ioRole = popularDeviceKinds.first.defaultRole;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  Future<void> _openKindPicker() async {
    final picked = await showDeviceKindPicker(
      context: context,
      selectedLabel: _kindPick.label,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _kindPick = picked;
      // 編集中は既存の役割を維持。新規 or 種類変更時のみデフォルトを追従。
      if (!widget.isEditing) {
        _ioRole = picked.defaultRole;
      }
      _kindError = null;
    });
  }

  void _submit() {
    setState(() {
      _kindError = _kindPick.label.trim().isEmpty ? '種類を選んでください' : null;
    });
    if (!(_formKey.currentState?.validate() ?? false) ||
        _kindError != null) {
      return;
    }
    Navigator.pop(
      context,
      DeviceItem(
        id: _itemId,
        name: _nameController.text.trim(),
        kind: _kindPick.label,
        ioRole: _ioRole,
        memo: _memoController.text.trim(),
        photoPath: _photoPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final maxHeight =
        ((size.height - bottom) * 0.92).clamp(160.0, size.height);
    final kindOption = _kindPick.option;
    final editing = widget.isEditing;
    return SafeArea(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Text(
                  editing ? 'デバイスを編集' : 'デバイスを追加',
                  style: PlugMapTextStyles.sheetTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  editing
                      ? '種類・役割などを変更できます。列が変わる役割変更では接続が外れます。製品名は任意です。'
                      : '未接続のデバイスはマップの「ほか」に入ります。製品名は任意です。',
                  style: const TextStyle(color: PlugMapColors.slate),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: '製品名（任意）',
                    hintText: '例: MacBook Pro',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '種類',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: PlugMapColors.slate,
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  color: PlugMapColors.mist,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: _openKindPicker,
                    borderRadius: BorderRadius.circular(12),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _kindError != null
                              ? Theme.of(context).colorScheme.error
                              : Colors.transparent,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _kindPick.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    kindOption?.description ??
                                        'カスタム種類（タップで変更）',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: PlugMapColors.slate,
                                      fontSize: 12.5,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.expand_more_rounded,
                              color: PlugMapColors.slate,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_kindError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _kindError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  '役割',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: PlugMapColors.slate,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<DeviceIoRole>(
                  segments: [
                    for (final role in DeviceIoRole.values)
                      ButtonSegment(
                        value: role,
                        label: Text(role.label),
                      ),
                  ],
                  selected: {_ioRole},
                  onSelectionChanged: (values) {
                    setState(() => _ioRole = values.first);
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  roleHelpText(_ioRole),
                  style: const TextStyle(
                    color: PlugMapColors.slate,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                ItemPhotoMemoFields(
                  itemId: _itemId,
                  memoController: _memoController,
                  photoPath: _photoPath,
                  onPhotoChanged: (path) => setState(() => _photoPath = path),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _submit,
                  child: Text(editing ? '保存する' : '追加する'),
                ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
