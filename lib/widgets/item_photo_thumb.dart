import 'dart:io';

import 'package:flutter/material.dart';

import '../data/item_photo_store.dart';
import '../theme/app_theme.dart';

/// 一覧・マップ用の小さな写真サムネ。無いときは [fallback] を表示。
class ItemPhotoThumb extends StatefulWidget {
  const ItemPhotoThumb({
    super.key,
    required this.photoPath,
    required this.size,
    required this.fallback,
    this.borderRadius,
    this.backgroundColor,
  });

  final String? photoPath;
  final double size;
  final Widget fallback;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;

  @override
  State<ItemPhotoThumb> createState() => _ItemPhotoThumbState();
}

class _ItemPhotoThumbState extends State<ItemPhotoThumb> {
  final _photos = ItemPhotoStore();
  File? _file;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant ItemPhotoThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoPath != widget.photoPath) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final path = widget.photoPath;
    if (path == null || path.isEmpty) {
      if (mounted) setState(() => _file = null);
      return;
    }
    final file = await _photos.localFile(path);
    if (!mounted) return;
    setState(() => _file = file.existsSync() ? file : null);
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(10);
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: _file != null
            ? Image.file(_file!, fit: BoxFit.cover)
            : ColoredBox(
                color: widget.backgroundColor ?? PlugMapColors.mist,
                child: Center(child: widget.fallback),
              ),
      ),
    );
  }
}

/// メモありを示す小さな印。
class ItemMemoMark extends StatelessWidget {
  const ItemMemoMark({super.key, this.size = 12});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.sticky_note_2_outlined,
      size: size,
      color: PlugMapColors.slate,
    );
  }
}

/// 写真・メモの有無をまとめたコンパクトな印。
class ItemMediaMarks extends StatelessWidget {
  const ItemMediaMarks({
    super.key,
    required this.hasPhoto,
    required this.hasMemo,
    this.iconSize = 12,
  });

  final bool hasPhoto;
  final bool hasMemo;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    if (!hasPhoto && !hasMemo) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasPhoto)
          Icon(
            Icons.photo_outlined,
            size: iconSize,
            color: PlugMapColors.slate,
          ),
        if (hasPhoto && hasMemo) SizedBox(width: iconSize * 0.25),
        if (hasMemo) ItemMemoMark(size: iconSize),
      ],
    );
  }
}
