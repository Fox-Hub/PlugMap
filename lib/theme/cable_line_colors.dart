import 'package:flutter/material.dart';

import 'app_theme.dart';

/// ケーブル接続線の色パレット（固定数）。
class CableLineColor {
  const CableLineColor({
    required this.id,
    required this.label,
    required this.color,
    required this.bright,
  });

  final String id;
  final String label;
  final Color color;
  final Color bright;
}

const cableLineColors = <CableLineColor>[
  CableLineColor(
    id: 'default',
    label: 'ミント',
    color: PlugMapColors.line,
    bright: PlugMapColors.lineBright,
  ),
  CableLineColor(
    id: 'teal',
    label: 'ティール',
    color: Color(0xFF5BA8A0),
    bright: Color(0xFF2DD4BF),
  ),
  CableLineColor(
    id: 'sky',
    label: 'スカイ',
    color: Color(0xFF7AA8D4),
    bright: Color(0xFF38BDF8),
  ),
  CableLineColor(
    id: 'violet',
    label: 'バイオレット',
    color: Color(0xFFA78BCA),
    bright: Color(0xFFC084FC),
  ),
  CableLineColor(
    id: 'rose',
    label: 'ローズ',
    color: Color(0xFFD4A0B0),
    bright: Color(0xFFFB7185),
  ),
  CableLineColor(
    id: 'amber',
    label: 'アンバー',
    color: Color(0xFFD2B48C),
    bright: Color(0xFFFBBF24),
  ),
  CableLineColor(
    id: 'slate',
    label: 'スレート',
    color: Color(0xFF94A3B8),
    bright: Color(0xFFCBD5E1),
  ),
];

CableLineColor cableLineColorById(String? id) {
  if (id == null || id.isEmpty) return cableLineColors.first;
  return cableLineColors.firstWhere(
    (c) => c.id == id,
    orElse: () => cableLineColors.first,
  );
}

/// 追加・編集フォーム用の色チップ列。
class CableLineColorPicker extends StatelessWidget {
  const CableLineColorPicker({
    super.key,
    required this.selectedId,
    required this.onChanged,
  });

  final String? selectedId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = selectedId ?? cableLineColors.first.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '線の色',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: PlugMapColors.slate,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final option in cableLineColors)
              Semantics(
                button: true,
                selected: current == option.id,
                label: option.label,
                child: InkWell(
                  onTap: () => onChanged(option.id),
                  customBorder: const CircleBorder(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: option.color,
                      border: Border.all(
                        color: current == option.id
                            ? PlugMapColors.ink
                            : Colors.white,
                        width: current == option.id ? 2.5 : 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: option.color.withValues(alpha: 0.35),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
