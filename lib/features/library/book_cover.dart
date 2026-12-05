import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/theme/app_theme.dart';

class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    this.width,
    this.height,
    this.radius = 16,
  });

  final Book book;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final path = book.coverPath;
    final hasCover = path != null && path.isNotEmpty;

    final placeholder = _Placeholder(book: book);

    return Semantics(
      image: true,
      label: 'Capa de ${book.title}',
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: t.surfaceAlt,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: t.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: hasCover
            ? Image.file(
                File(path),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stack) => placeholder,
              )
            : placeholder,
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final initials = book.title
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.substring(0, 1).toUpperCase())
        .join();

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.surfaceAlt, t.accentSoft],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_stories_rounded, color: t.accent, size: 26),
            const SizedBox(height: 6),
            Text(
              initials,
              style: context.type.titleMedium?.copyWith(
                color: t.accent,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
