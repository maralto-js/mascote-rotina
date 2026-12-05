import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mascote_rotina/core/db/app_database.dart';
import 'package:mascote_rotina/core/db/library_dao.dart';

void main() {
  late AppDatabase db;
  late LibraryDao dao;
  var hashSeed = 0;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = LibraryDao(db);
  });

  tearDown(() => db.close());

  Future<Book> makeBook({int pageCount = 10, String shelf = 'reading'}) {
    hashSeed++;
    return dao.insertImportedBook(
      id: 'book-$hashSeed',
      title: 'Livro $hashSeed',
      kind: 'comic',
      shelf: shelf,
      filePath: '/tmp/book-$hashSeed.pdf',
      fileHash: 'hash-$hashSeed',
      fileBytes: 1000,
      pageCount: pageCount,
    );
  }

  test('uma página conta uma vez por dia', () async {
    final book = await makeBook();
    final first = await dao.recordPageRead(book.id, 3);
    final again = await dao.recordPageRead(book.id, 3);

    expect(first.recorded, isTrue);
    expect(again.recorded, isFalse);
    expect(await dao.pagesReadOn(DateTime.now()), 1);

    final updated = await dao.bookById(book.id);
    expect(updated!.lastPage, 3);
    expect(updated.maxPage, 3);
    expect(updated.startedAt, isNotNull);
    expect(updated.lastReadAt, isNotNull);
  });

  test('página diferente no mesmo dia soma, mas não infla', () async {
    final book = await makeBook();
    await dao.recordPageRead(book.id, 1);
    await dao.recordPageRead(book.id, 2);
    await dao.recordPageRead(book.id, 2);

    expect(await dao.pagesReadOn(DateTime.now()), 2);
    final pages = await dao.readPages(book.id);
    expect(pages, {1, 2});
  });

  test('setLastPage não conta página lida', () async {
    final book = await makeBook();
    await dao.setLastPage(book.id, 7);

    expect(await dao.pagesReadOn(DateTime.now()), 0);
    final updated = await dao.bookById(book.id);
    expect(updated!.lastPage, 7);
    expect(updated.maxPage, 0);
  });

  test('atingir a última página conclui e desfazer reverte', () async {
    final book = await makeBook(pageCount: 3);
    final outcome = await dao.recordPageRead(book.id, 3);

    expect(outcome.justCompleted, isTrue);
    var updated = await dao.bookById(book.id);
    expect(updated!.shelf, 'done');
    expect(updated.finishedAt, isNotNull);

    await dao.undoCompletion(book.id);
    updated = await dao.bookById(book.id);
    expect(updated!.shelf, 'reading');
    expect(updated.finishedAt, isNull);
  });

  test('reler um livro concluído mantém a estante e a data original', () async {
    final book = await makeBook(pageCount: 2);
    await dao.recordPageRead(book.id, 2);
    final finished = (await dao.bookById(book.id))!.finishedAt;

    await dao.beginReading(book.id);
    var updated = await dao.bookById(book.id);
    expect(updated!.shelf, 'done');
    expect(updated.finishedAt, finished);

    await dao.recordPageRead(book.id, 1);
    updated = await dao.bookById(book.id);
    expect(updated!.shelf, 'done');
    expect(updated.finishedAt, finished);
    expect(updated.lastPage, 1);
  });

  test('abrir um livro "quero ler" move para "lendo"', () async {
    final book = await makeBook(shelf: 'want');
    await dao.beginReading(book.id);
    final updated = await dao.bookById(book.id);
    expect(updated!.shelf, 'reading');
    expect(updated.startedAt, isNotNull);
  });

  test('capítulos calculam o fim a partir do próximo', () async {
    final book = await makeBook(pageCount: 10);
    await dao.addChapter(book.id, 'Um', 1);
    await dao.addChapter(book.id, 'Dois', 5);
    await dao.addChapter(book.id, 'Três', 8);

    final views = await dao.chapterViews(book.id);
    expect(views.map((v) => v.endPage), [4, 7, 10]);
    expect(views.first.isDone(4), isTrue);
    expect(views.first.isDone(3), isFalse);
  });

  test('meta diária padrão é 20 e pode mudar', () async {
    expect(await dao.dailyGoal(), 20);
    await dao.setSetting('daily_page_goal', '35');
    expect(await dao.dailyGoal(), 35);
  });

  test('remover arquivo mantém progresso e permite reconectar', () async {
    final book = await makeBook();
    await dao.recordPageRead(book.id, 4);
    await dao.removeBookFile(book.id);

    var updated = await dao.bookById(book.id);
    expect(updated!.filePath, isEmpty);
    expect(updated.maxPage, 4);

    final sameHash = await dao.findByHash('hash-$hashSeed');
    expect(sameHash?.id, book.id);

    await dao.reattachBookFile(
      book.id,
      filePath: '/tmp/religado.pdf',
      coverPath: null,
      fileBytes: 2000,
      pageCount: 10,
    );
    updated = await dao.bookById(book.id);
    expect(updated!.filePath, '/tmp/religado.pdf');
    expect(updated.maxPage, 4);
  });

  test('reabrir na última página já lida não re-conclui após desfazer', () async {
    final book = await makeBook(pageCount: 2);
    await dao.recordPageRead(book.id, 2);
    await dao.undoCompletion(book.id);

    final again = await dao.recordPageRead(book.id, 2);
    expect(again.recorded, isFalse);
    expect(again.justCompleted, isFalse);
    expect((await dao.bookById(book.id))!.shelf, 'reading');
  });
}
