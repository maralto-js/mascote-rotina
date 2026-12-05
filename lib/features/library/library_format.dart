import 'package:intl/intl.dart';

import '../../core/db/app_database.dart';

const shelfOrder = ['reading', 'want', 'done', 'dropped'];

String shelfLabel(String shelf) {
  switch (shelf) {
    case 'want':
      return 'Quero ler';
    case 'reading':
      return 'Lendo';
    case 'done':
      return 'Lido';
    case 'dropped':
      return 'Abandonado';
  }
  return shelf;
}

String kindLabel(String kind) {
  switch (kind) {
    case 'book':
      return 'Livro';
    case 'manga':
      return 'Mangá';
    case 'comic':
      return 'HQ';
  }
  return kind;
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(mb >= 100 ? 0 : 1)} MB';
  final gb = mb / 1024;
  return '${gb.toStringAsFixed(gb >= 10 ? 0 : 1)} GB';
}

String shortDate(DateTime? date) {
  if (date == null) return '—';
  return DateFormat('d MMM y', 'pt_BR').format(date);
}

String monthYear(DateTime? date) {
  if (date == null) return '—';
  return DateFormat("MMM 'de' y", 'pt_BR').format(date);
}

int daysBetween(DateTime? start, DateTime? end) {
  if (start == null || end == null) return 0;
  final a = DateTime(start.year, start.month, start.day);
  final b = DateTime(end.year, end.month, end.day);
  final days = b.difference(a).inDays;
  return days < 1 ? 1 : days;
}

double bookProgress(Book book) {
  if (book.pageCount <= 0) return 0;
  return (book.maxPage / book.pageCount).clamp(0.0, 1.0);
}

/// Página onde o leitor deve abrir: a última lida ou a primeira.
int resumePage(Book book) {
  if (book.lastPage <= 0) return 1;
  return book.lastPage.clamp(1, book.pageCount);
}

String pageLabel(int page, int total) => 'página $page de $total';

String plural(int count, String one, String many) =>
    '$count ${count == 1 ? one : many}';
