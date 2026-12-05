import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/item_photo_store.dart';
import '../layout/adaptive_panel.dart';
import '../theme/app_theme.dart';

/// 登録・編集フォーム用の写真プレビュー＋メモ欄。
class ItemPhotoMemoFields extends StatefulWidget {
  const ItemPhotoMemoFields({
    super.key,
    required this.itemId,
    required this.memoController,
    required this.photoPath,
    required this.onPhotoChanged,
    this.photos,
  });

  final String itemId;
  final TextEditingController memoController;
  final String? photoPath;
  final ValueChanged<String?> onPhotoChanged;
  final ItemPhotoStore? photos;

  @override
  State<ItemPhotoMemoFields> createState() => _ItemPhotoMemoFieldsState();
}

class _ItemPhotoMemoFieldsState extends State<ItemPhotoMemoFields> {
  final _picker = ImagePicker();
  late final ItemPhotoStore _photos =
      widget.photos ?? ItemPhotoStore();
  File? _previewFile;
  bool _loadingPreview = false;

  @override
  void initState() {
    super.initState();
    _loadPreview(widget.photoPath);
  }

  @override
  void didUpdateWidget(covariant ItemPhotoMemoFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoPath != widget.photoPath) {
      _loadPreview(widget.photoPath);
    }
  }

  Future<void> _loadPreview(String? relativePath) async {
    if (relativePath == null || relativePath.isEmpty) {
      setState(() => _previewFile = null);
      return;
    }
    setState(() => _loadingPreview = true);
    final file = await _photos.localFile(relativePath);
    if (!mounted) return;
    setState(() {
      _previewFile = file.existsSync() ? file : null;
      _loadingPreview = false;
    });
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final relative = await _photos.savePickedFile(
        itemId: widget.itemId,
        sourcePath: picked.path,
      );
      widget.onPhotoChanged(relative);
      await _loadPreview(relative);
    } catch (e) {
      if (!mounted) return;
      final channelBroken = e.toString().contains('channel-error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            channelBroken
                ? '写真機能の初期化に失敗しました。アプリを完全に再起動してください。'
                : '写真の取得に失敗しました。',
          ),
        ),
      );
    }
  }

  Future<void> _showSourceSheet() async {
    final source = await showPlugMapPanel<ImageSource>(
      context: context,
      builder: (context) {
        final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('写真を追加', style: PlugMapTextStyles.sheetTitle),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('ライブラリから選ぶ'),
                    onTap: () => Navigator.pop(context, ImageSource.gallery),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.photo_camera_outlined),
                    title: const Text('カメラで撮る'),
                    onTap: () => Navigator.pop(context, ImageSource.camera),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (source == null || !mounted) return;
    await _pick(source);
  }

  Future<void> _clearPhoto() async {
    await _photos.deleteLocal(widget.photoPath);
    await _photos.deleteLocalForItem(widget.itemId);
    widget.onPhotoChanged(null);
    if (!mounted) return;
    setState(() => _previewFile = null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '写真',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: PlugMapColors.slate,
          ),
        ),
        const SizedBox(height: 8),
        if (_loadingPreview)
          const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_previewFile != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    _previewFile!,
                    fit: BoxFit.cover,
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: '写真を削除',
                        onPressed: _clearPhoto,
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: FilledButton.tonal(
                      onPressed: _showSourceSheet,
                      child: const Text('差し替え'),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: _showSourceSheet,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('写真を追加（任意）'),
          ),
        const SizedBox(height: 14),
        TextFormField(
          controller: widget.memoController,
          minLines: 2,
          maxLines: 5,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            labelText: 'メモ（任意）',
            hintText: '置き場所や注意点など',
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }
}

/// 詳細シート用の写真＋メモ表示。未登録時はプレースホルダから編集へ誘導する。
class ItemPhotoMemoDetail extends StatefulWidget {
  const ItemPhotoMemoDetail({
    super.key,
    required this.photoPath,
    required this.memo,
    this.onEdit,
    this.photos,
  });

  final String? photoPath;
  final String memo;
  final VoidCallback? onEdit;
  final ItemPhotoStore? photos;

  @override
  State<ItemPhotoMemoDetail> createState() => _ItemPhotoMemoDetailState();
}

class _ItemPhotoMemoDetailState extends State<ItemPhotoMemoDetail> {
  late final ItemPhotoStore _photos =
      widget.photos ?? ItemPhotoStore();
  File? _file;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant ItemPhotoMemoDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoPath != widget.photoPath) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final path = widget.photoPath;
    if (path == null || path.isEmpty) {
      setState(() => _file = null);
      return;
    }
    final file = await _photos.localFile(path);
    if (!mounted) return;
    setState(() => _file = file.existsSync() ? file : null);
  }

  void _edit() => widget.onEdit?.call();

  Future<void> _openViewer() async {
    final file = _file;
    if (file == null) return;
    await showItemPhotoViewer(context: context, file: file);
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _file != null;
    final hasMemo = widget.memo.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasPhoto)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _openViewer,
              borderRadius: BorderRadius.circular(12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(_file!, fit: BoxFit.cover),
                      const Positioned(
                        right: 8,
                        bottom: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.zoom_in_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '拡大',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else
          Material(
            color: PlugMapColors.mist,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: widget.onEdit == null ? null : _edit,
              borderRadius: BorderRadius.circular(12),
              child: const SizedBox(
                height: 96,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_a_photo_outlined,
                      color: PlugMapColors.slate,
                    ),
                    SizedBox(height: 6),
                    Text(
                      '写真を追加',
                      style: TextStyle(
                        color: PlugMapColors.slate,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'メモ',
          style: TextStyle(
            color: PlugMapColors.slate,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        if (hasMemo)
          Text(
            widget.memo,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          )
        else
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onEdit == null ? null : _edit,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'メモはまだありません。タップして追加',
                  style: TextStyle(
                    color: PlugMapColors.slate,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}

Future<void> showItemPhotoViewer({
  required BuildContext context,
  required File file,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (context, animation, secondaryAnimation) {
        return FadeTransition(
          opacity: animation,
          child: _ItemPhotoViewerPage(file: file),
        );
      },
    ),
  );
}

class _ItemPhotoViewerPage extends StatelessWidget {
  const _ItemPhotoViewerPage({required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: Image.file(file, fit: BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 8,
              child: IconButton.filledTonal(
                tooltip: '閉じる',
                onPressed: () => Navigator.pop(context),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
