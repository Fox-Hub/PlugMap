import 'package:flutter/material.dart';

import '../data/tutorial_prefs.dart';
import '../theme/app_theme.dart';

class _TutorialPage {
  const _TutorialPage({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;
}

const _pages = <_TutorialPage>[
  _TutorialPage(
    icon: Icons.cable_rounded,
    title: 'つなぐ',
    body: 'デバイスやケーブルをタップして接続します。'
        '出力 → ケーブル → 入力の順で選べます。'
        '詳細はカードの「i」から開けます。',
  ),
  _TutorialPage(
    icon: Icons.inventory_2_outlined,
    title: '余りを使う',
    body: 'つながっていないケーブルは「余り」に入ります。'
        'そこから選ぶと、すぐ接続の起点にできます。',
  ),
  _TutorialPage(
    icon: Icons.swap_vert_rounded,
    title: '並べ替えと色',
    body: 'マップ上のケーブルを長押しして上下に動かすと並び替えできます。'
        '線の色はケーブルの編集画面で変えられます。',
  ),
];

/// 初回／再表示用の短いチュートリアル。閉じたタイミングで既読にする。
Future<void> showAppTutorial(
  BuildContext context, {
  bool force = false,
}) async {
  if (!force && await TutorialPrefs.hasSeen()) return;
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) => const _TutorialDialog(),
  );

  await TutorialPrefs.markSeen();
}

class _TutorialDialog extends StatefulWidget {
  const _TutorialDialog();

  @override
  State<_TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<_TutorialDialog> {
  final _controller = PageController();
  var _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _next() {
    if (_index >= _pages.length - 1) {
      _close();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final maxWidth = size.width < 520 ? size.width - 32 : 420.0;
    final maxHeight = (size.height - 48).clamp(220.0, 520.0);

    return Dialog(
      backgroundColor: PlugMapColors.paper,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '使い方',
                      style: PlugMapTextStyles.sheetTitle,
                    ),
                  ),
                  TextButton(
                    onPressed: _close,
                    child: const Text('スキップ'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (value) => setState(() => _index = value),
                  itemBuilder: (context, index) {
                    final page = _pages[index];
                    final compact = maxHeight < 360;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            SizedBox(height: compact ? 4 : 12),
                            Container(
                              width: compact ? 56 : 72,
                              height: compact ? 56 : 72,
                              decoration: BoxDecoration(
                                color: PlugMapColors.tealSoft,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Icon(
                                page.icon,
                                size: compact ? 28 : 34,
                                color: PlugMapColors.teal,
                              ),
                            ),
                            SizedBox(height: compact ? 12 : 20),
                            Text(
                              page.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: compact ? 18 : 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              page.body,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: PlugMapColors.slate,
                                height: 1.45,
                                fontSize: 14.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _index ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? PlugMapColors.teal
                            : PlugMapColors.mist,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _next,
                child: Text(
                  _index >= _pages.length - 1 ? 'はじめる' : '次へ',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
