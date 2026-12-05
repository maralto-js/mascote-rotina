import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:uuid/uuid.dart';

import '../../core/db/app_database.dart';
import '../../core/db/library_dao.dart';
import '../../core/storage/device_storage.dart';

/// Arquivo escolhido e analisado, mas ainda não salvo no banco.
class ImportDraft {
  ImportDraft({
    required this.fileName,
    required this.sourcePath,
    required this.hash,
    required this.bytes,
    required this.title,
    required this.author,
    required this.pageCount,
    required this.chapters,
    required this.coverBytes,
    required this.spaceWarning,
    this.existingBookId,
  });

  final String fileName;
  final String sourcePath;
  final String hash;
  final int bytes;
  final String title;
  final String? author;
  final int pageCount;
  final List<ChapterDraft> chapters;
  final Uint8List? coverBytes;
  final String? spaceWarning;

  /// Preenchido quando o PDF já pertence a um livro que perdeu o arquivo.
  final String? existingBookId;

  bool get isReattach => existingBookId != null;
}

class ImportFailure {
  const ImportFailure(this.fileName, this.message);

  final String fileName;
  final String message;
}

class ImportPickResult {
  const ImportPickResult({
    required this.drafts,
    required this.failures,
    required this.duplicates,
  });

  final List<ImportDraft> drafts;
  final List<ImportFailure> failures;
  final int duplicates;
}

/// Importa PDFs escolhidos pelo seletor do sistema (SAF).
///
/// O arquivo original pode estar no cache do seletor, então hash e cópia
/// acontecem antes de qualquer passo demorado. A cópia definitiva só é feita
/// depois da confirmação do usuário.
class ImportService {
  ImportService(this.dao);

  final LibraryDao dao;

  static const _uuid = Uuid();

  Future<Directory> libraryDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'library'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> coversDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'covers'));
    await dir.create(recursive: true);
    return dir;
  }

  /// Abre o seletor e prepara cada PDF: hash, deduplicação, contagem de
  /// páginas, sumário e capa. Nada é gravado no banco ainda.
  Future<ImportPickResult> pickAndPrepare({
    void Function()? onPicked,
    void Function(int index, int total, String name)? onProgress,
  }) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Escolher PDF',
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    onPicked?.call();
    if (files.isEmpty) {
      return const ImportPickResult(drafts: [], failures: [], duplicates: 0);
    }

    final drafts = <ImportDraft>[];
    final failures = <ImportFailure>[];
    final seenHashes = <String>{};
    var duplicates = 0;

    for (var i = 0; i < files.length; i++) {
      final file = files[i];
      onProgress?.call(i, files.length, file.name);
      final path = file.path;
      if (path == null) {
        failures.add(ImportFailure(
          file.name,
          'O seletor não entregou uma cópia local do arquivo.',
        ));
        continue;
      }

      try {
        final hash = await _hashFile(file);
        if (!seenHashes.add(hash)) {
          duplicates++;
          continue;
        }
        final existing = await dao.findByHash(hash);
        if (existing != null && existing.filePath.isNotEmpty) {
          duplicates++;
          continue;
        }

        final length = await file.length() ?? await File(path).length();
        final parsed = _parseName(file.name);
        final analysis = await _analyzePdf(path);

        String? warning;
        final free = await DeviceStorage.freeBytes();
        if (free != null && free < length * 3) {
          warning = 'Pouco espaço livre para importar com folga. '
              'O arquivo tem ${_mb(length)} e o aparelho tem ${_mb(free)} livres.';
        }

        drafts.add(ImportDraft(
          fileName: file.name,
          sourcePath: path,
          hash: hash,
          bytes: length,
          title: existing?.title ?? parsed.title,
          author: existing?.author ?? parsed.author,
          pageCount: analysis.pageCount,
          chapters: analysis.chapters,
          coverBytes: analysis.coverBytes,
          spaceWarning: warning,
          existingBookId: existing?.id,
        ));
      } on PdfPasswordException {
        failures.add(ImportFailure(
          file.name,
          'PDF protegido por senha. Remova a senha antes de importar.',
        ));
      } catch (error) {
        failures.add(ImportFailure(
          file.name,
          'Não foi possível ler este PDF (${_short(error)}).',
        ));
      }
    }

    return ImportPickResult(
      drafts: drafts,
      failures: failures,
      duplicates: duplicates,
    );
  }

  /// Copia o PDF e a capa e grava o livro com os capítulos do sumário.
  Future<Book> commit(
    ImportDraft draft, {
    required String title,
    String? author,
    required String kind,
    required String shelf,
  }) async {
    final id = _uuid.v4();
    final library = await libraryDir();
    final target = File(p.join(library.path, '${draft.hash}.pdf'));
    var copied = false;

    if (!await target.exists()) {
      await File(draft.sourcePath).copy(target.path);
      copied = true;
    }

    final existingId = draft.existingBookId;
    final coverId = existingId ?? id;

    String? coverPath;
    if (draft.coverBytes != null) {
      final covers = await coversDir();
      final cover = File(p.join(covers.path, '$coverId.png'));
      await cover.writeAsBytes(draft.coverBytes!, flush: true);
      coverPath = cover.path;
    }

    try {
      if (existingId != null) {
        final existing = await dao.bookById(existingId);
        await dao.reattachBookFile(
          existingId,
          filePath: target.path,
          coverPath: coverPath,
          fileBytes: draft.bytes,
          pageCount: draft.pageCount,
        );
        await dao.updateMetadata(
          existingId,
          title: title,
          author: author,
          kind: kind,
          shelf: existing?.shelf ?? shelf,
        );
        if (draft.chapters.isNotEmpty &&
            (await dao.chaptersOf(existingId)).isEmpty) {
          await dao.insertChapters(existingId, draft.chapters);
        }
        return (await dao.bookById(existingId))!;
      }

      return await dao.insertImportedBook(
        id: id,
        title: title,
        author: author,
        kind: kind,
        shelf: shelf,
        filePath: target.path,
        fileHash: draft.hash,
        fileBytes: draft.bytes,
        pageCount: draft.pageCount,
        coverPath: coverPath,
        chapters: draft.chapters,
      );
    } catch (_) {
      if (copied) {
        try {
          await target.delete();
        } catch (_) {
          // A cópia pode já ter sido removida.
        }
      }
      final cover = coverPath;
      if (cover != null) {
        try {
          await File(cover).delete();
        } catch (_) {
          // A capa pode não ter sido gravada.
        }
      }
      rethrow;
    }
  }

  Future<String> _hashFile(PlatformFile file) async {
    Digest? digest;
    final input = sha256.startChunkedConversion(
      ChunkedConversionSink<Digest>.withCallback(
        (values) => digest = values.single,
      ),
    );
    await for (final chunk in file.readAsByteStream()) {
      input.add(chunk);
    }
    input.close();
    return digest!.toString();
  }

  Future<_PdfAnalysis> _analyzePdf(String path) async {
    PdfDocument? document;
    try {
      document = await PdfDocument.openFile(path, useProgressiveLoading: true);
      final pageCount = document.pages.length;
      if (pageCount <= 0) {
        throw const FormatException('PDF sem páginas');
      }

      List<ChapterDraft> chapters = const [];
      try {
        final outline = await document.loadOutline();
        chapters = _chaptersFromOutline(outline, pageCount);
      } catch (_) {
        // Sumário quebrado não impede a importação.
      }

      Uint8List? cover;
      try {
        final page = document.pages.first;
        final width = 480;
        final height = (width * page.height / page.width).round();
        final image = await page.render(width: width, height: height);
        if (image != null) {
          final decoded = await image.createImage();
          final data = await decoded.toByteData(format: ui.ImageByteFormat.png);
          decoded.dispose();
          image.dispose();
          cover = data?.buffer.asUint8List();
        }
      } catch (_) {
        // Sem capa: a grade mostra um placeholder.
      }

      return _PdfAnalysis(
        pageCount: pageCount,
        chapters: chapters,
        coverBytes: cover,
      );
    } finally {
      await document?.dispose();
    }
  }

  static List<ChapterDraft> _chaptersFromOutline(
    List<PdfOutlineNode> outline,
    int pageCount,
  ) {
    var nodes = outline;
    if (nodes.isNotEmpty &&
        nodes.every((n) => n.dest == null) &&
        nodes.any((n) => n.children.isNotEmpty)) {
      nodes = [for (final n in nodes) ...n.children];
    }

    final seen = <int>{};
    final drafts = <ChapterDraft>[];
    for (final node in nodes) {
      final page = node.dest?.pageNumber;
      if (page == null || page < 1 || page > pageCount) continue;
      if (!seen.add(page)) continue;
      final title = node.title.trim();
      if (title.isEmpty) continue;
      drafts.add(ChapterDraft(title: title, startPage: page));
    }
    drafts.sort((a, b) => a.startPage.compareTo(b.startPage));
    return drafts;
  }

  static _ParsedName _parseName(String fileName) {
    var base = p.basenameWithoutExtension(fileName);
    base = base.replaceAll(
      RegExp(r'\s*\([^)]*\.(?:org|com|net|br|io)\)\s*', caseSensitive: false),
      ' ',
    );
    base = base.replaceAll(
      RegExp(r'\s*\[(?:OCR|HQ|PT-?BR|PDF)\]\s*', caseSensitive: false),
      ' ',
    );
    base = base.replaceAll(RegExp(r'\s*\((?:19|20)\d{2}\)\s*$'), ' ');
    base = base.replaceAll(RegExp(r'\s*\(\d+\)\s*$'), ' ');
    base = base.replaceAll('_', ' ');
    base = base.replaceAll(RegExp(r'\s+'), ' ').trim();
    base = base.replaceAll(RegExp(r'^[\-–—\s]+|[\-–—\s]+$'), '');

    final parts = base.split(RegExp(r'\s+[-–—]\s+'));
    if (parts.length >= 2) {
      final title = parts.first.trim();
      final author = parts.sublist(1).join(' - ').trim();
      return _ParsedName(
        title: title.isEmpty ? p.basenameWithoutExtension(fileName) : title,
        author: author.isEmpty ? null : author,
      );
    }
    return _ParsedName(
      title: base.isEmpty ? p.basenameWithoutExtension(fileName) : base,
      author: null,
    );
  }

  static String _mb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(mb >= 100 ? 0 : 1)} MB';
  }

  static String _short(Object error) {
    final text = error.toString().replaceFirst('Exception: ', '');
    return text.length > 80 ? '${text.substring(0, 77)}…' : text;
  }
}

class _PdfAnalysis {
  const _PdfAnalysis({
    required this.pageCount,
    required this.chapters,
    required this.coverBytes,
  });

  final int pageCount;
  final List<ChapterDraft> chapters;
  final Uint8List? coverBytes;
}

class _ParsedName {
  const _ParsedName({required this.title, required this.author});

  final String title;
  final String? author;
}
