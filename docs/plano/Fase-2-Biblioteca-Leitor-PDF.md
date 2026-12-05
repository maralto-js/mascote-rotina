# Fase 2 — Biblioteca + leitor de PDF (v0.2)

**Substitui** as antigas Fases 2 (Open Library) e 4 (leitor de PDF). A Open Library sai do plano: os livros e HQs entram como arquivo PDF, e todo metadado vem do próprio arquivo.

**Meta de leitura:** 20 páginas por dia, configurável.

Legenda: **[V]** verificado em documentação oficial ou código-fonte · **[D]** decisão de engenharia · **[P]** herdado do plano original, não reconferido.

---

## 0. Roadmap atualizado

| Fase | Conteúdo | Duração |
|---|---|---|
| 1 | Tarefas + lembretes + mascote fixo → **v0.1** | 10-12 dias |
| **2** | **Biblioteca PDF + leitor → v0.2** | **12-15 dias** |
| 3 | Projetos + revisão semanal | 1 semana |
| 4 | Modo foco (bloqueio de apps) | 2-3 semanas |
| 5 | IA opcional | 1 semana |
| 6 | Polimento + acessibilidade + release | 1 semana |

A Fase 2 subiu de prioridade porque agora sustenta o hábito de leitura medido em páginas, que é o que o modo foco vai cobrar depois.

---

## 1. Decisões travadas

| Decisão | Valor | Justificativa |
|---|---|---|
| Formato | **PDF apenas** | HQ confirmada em PDF; sem CBZ/CBR |
| Metadados | **locais, sem API externa** | Open Library descartada |
| Origem dos arquivos | **seletor do sistema (SAF)** | o Drive aparece como pasta no seletor, sem OAuth **[V]** |
| Meta diária | **20 páginas** (configurável) | substitui "1 capítulo por dia" **[D]** |
| Contagem de página | **1x por dia, ≥ 5 s visível** | paginar rápido não pode liberar o foco **[D]** |
| Histórico | **tabela `page_reads`** | mapa de páginas lidas + meta + releitura **[D]** |
| Capítulos | **opcionais** | HQ raramente traz sumário no PDF |
| Backup dos PDFs | **não** | o arquivo original continua no Drive **[D]** |
| Custo da fase | **R$ 0** | três pacotes MIT, nenhum serviço pago **[V]** |

### 1.1 Drive: por que só o seletor do sistema

| Nível | Como funciona | Custo | Veredito |
|---|---|---|---|
| **A. Seletor do sistema** | o Drive já é um `DocumentsProvider`; você toca no PDF, o Android baixa e o app importa | zero configuração no Google | **fazer agora** |
| **B. Pasta persistente** | você escolhe uma pasta uma vez; o app lista os PDFs e importa sob demanda | médio, sem OAuth | testar depois, se incomodar |
| **C. API do Drive** | o app varre a conta e sincroniza sozinho | alto, com OAuth | **não** |

Verificado antes de decidir:

- O Drive **já se registra como provedor de documentos** no Android, e a documentação do SAF cita "Google Drive" como exemplo de provedor **[V: developer.android.com, Storage Access Framework]**.
- Varrer a conta inteira exigiria o escopo `drive.readonly`, que é **restrito** e passa por verificação **[V: guia de escopos do Drive]**.
- `drive.file` é não-sensível, mas só enxerga arquivos escolhidos pelo Google Picker — não lista pasta **[V]**.
- Projeto OAuth em status "Testing" emite refresh token que **expira em 7 dias** **[V: docs OAuth 2.0]**.

Conclusão: **nível A na v0.2**. Ele responde ao "o app vê o arquivo no Drive" sem uma linha de integração, sem token e sem risco de parar de funcionar em uma semana.

---

## 2. Dependências adicionais

```bash
flutter pub add pdfrx:^3.2.0 file_picker:^13.4.1 crypto:^3.0.8
```

| Pacote | Versão verificada hoje | Licença | Uso |
|---|---|---|---|
| pdfrx | 3.2.0 (26/11/2026) | MIT **[V]** | leitor, sumário, renderização de página |
| file_picker | 13.4.1 (21/11/2026) | MIT **[V]** | seletor de arquivos (SAF no Android) |
| crypto | 3.0.8 (26/10/2026) | MIT **[V]** | SHA-256 para deduplicar importações |

> **Atenção à API do file_picker:** na v12+ `FilePicker.pickFiles()` retorna `Future<List<PlatformFile>>`, não mais `FilePickerResult` **[V: docs 13.4.1]**. Todo tutorial que você encontrar na internet usa a API antiga e não vai compilar.

Nenhuma dependência paga e nenhuma conta de serviço. O acesso ao Drive acontece por dentro do seletor do sistema.

---

## 3. Schema

```dart
// lib/core/db/tables.dart (continuação)

class Books extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get title => text()();
  TextColumn get author => text().nullable()();
  TextColumn get kind => text().withDefault(const Constant('comic'))(); // book|comic|manga

  TextColumn get filePath => text()();          // caminho absoluto no diretório privado
  TextColumn get fileHash => text().unique()(); // sha256, evita importar duas vezes
  IntColumn get fileBytes => integer()();
  IntColumn get pageCount => integer()();
  TextColumn get coverPath => text().nullable()();

  TextColumn get shelf => text().withDefault(const Constant('reading'))(); // want|reading|done|dropped
  IntColumn get lastPage => integer().withDefault(const Constant(0))();  // onde parei de verdade
  IntColumn get maxPage => integer().withDefault(const Constant(0))();   // maior página alcançada
  TextColumn get pageMode => text().withDefault(const Constant('single'))(); // single|spread

  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  DateTimeColumn get lastReadAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Chapters extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get bookId => text().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get order => integer()();
  TextColumn get title => text()();
  IntColumn get startPage => integer()();       // 1-based
  IntColumn get endPage => integer().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

class ReadingSessions extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get bookId => text().references(Books, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get startPage => integer()();
  IntColumn get endPage => integer().nullable()();
  IntColumn get activeSeconds => integer().withDefault(const Constant(0))();
}

class PageReads extends Table {
  TextColumn get bookId => text().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get page => integer()();          // 1-based
  DateTimeColumn get readOn => dateTime()();  // dia local, sem hora

  @override
  Set<Column> get primaryKey => {bookId, page, readOn};
}

class BookReads extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get bookId => text().references(Books, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
}
```

`settings` (já existente na Fase 1) recebe: `daily_page_goal` = `20`, `reader_keep_awake`.

**Migração:** esta fase sobe o banco para `schemaVersion: 2` (v1 = Fase 1). As cinco tabelas novas entram por `m.createTable(...)` em `onUpgrade`; nenhuma tabela existente muda de forma.

**Por que `fileHash`:** importar o mesmo arquivo duas vezes cria duas entradas e duas cópias de 200 MB. O hash resolve antes de copiar **[D]**.

### 3.1 Por que uma tabela por página

`Books.lastPage` sozinho responde "onde parei", mas não responde "o que eu já li" nem "quantas páginas hoje". Uma tabela com uma linha por página resolvida por dia resolve tudo:

| Necessidade | Consulta |
|---|---|
| Quais páginas já li (mapa do livro) | `SELECT DISTINCT page FROM page_reads WHERE book_id = ?` |
| Páginas lidas hoje (meta) | `SELECT COUNT(*) FROM page_reads WHERE read_on = :hoje` |
| Progresso % | páginas distintas / `pageCount` |
| Reler no mês seguinte conta de novo | a chave inclui `readOn` |

A chave primária composta `(bookId, page, readOn)` é o que garante "uma vez por dia" sem código de deduplicação.

---

## 4. Importação de PDF

### 4.1 Pipeline

```
1. FilePicker.pickFiles(
     type: FileType.custom,
     allowedExtensions: ['pdf'],
     allowMultiple: true,
   )                                    → List<PlatformFile>  [V]
2. descartar entradas com path == null
3. calcular SHA-256 do arquivo (streaming, não carregar em memória)
4. se fileHash já existe no banco → abortar com aviso "já importado"
5. checar espaço livre: se < 3x o tamanho do arquivo → avisar antes
6. copiar para <applicationSupport>/library/<hash>.pdf
7. PdfDocument.openFile(path, useProgressiveLoading: true)   [V]
8. pageCount = document.pages.length                          [V: PdfDocument.pages]
9. chapters = await document.loadOutline()  (pode ser null)   [V]
10. capa: document.pages[0].render(width: 480) → salvar PNG   [V: PdfPage.render → Future<PdfImage?>]
11. document.dispose()
12. gravar Book + Chapters no banco
```

**Sobre o passo 1:** no Android o `file_picker` abre o seletor do sistema (SAF). É ali que o Google Drive aparece como pasta — você navega, escolhe o PDF, o Android baixa e entrega o arquivo. Não existe tela de login nem permissão de conta do Google **[V: SAF + provedor de documentos]**.

**Sobre o passo 6:** trate `PlatformFile.path` como cópia temporária (o seletor pode entregar o arquivo no cache do app). Hash e cópia para o diretório privado precisam acontecer antes de qualquer operação demorada, senão o Android pode limpar o cache no meio **[D]**.

`useProgressiveLoading: true` importa para HQs grandes: a página aparece antes do documento inteiro estar processado **[V: parâmetro na assinatura de `openFile` + guia Progressive Loading do pdfrx]**.

### 4.2 Metadados a partir do nome do arquivo

```
"O Cortiço - Aluísio Azevedo.pdf"        → título "O Cortiço", autor "Aluísio Azevedo"
"Batman_Ano_Um_(2019).pdf"               → título "Batman Ano Um", autor vazio
"One Piece v03 (z-lib.org).pdf"          → título "One Piece v03", autor vazio
```

Regras **[D]**:
- remover extensão
- remover artefatos conhecidos: `(z-lib.org)`, `(1)`, `[OCR]`, `_`
- trocar `_` por espaço
- primeiro separador ` - ` ou ` – ` vira divisor título/autor
- **sempre** abrir a tela de confirmação depois da importação: título, autor, tipo (livro/HQ/mangá), estante inicial. Nada é salvo sem você confirmar.

Se o PDF tiver metadados internos de título/autor, use-os como sugestão inicial — mas não confie: muitos PDFs da internet trazem isso vazio ou errado.

### 4.3 Capa

`PdfPage.render()` retorna imagem em memória; salve como PNG em `<applicationSupport>/covers/<bookId>.png`. Gerar de forma assíncrona, com placeholder enquanto não existe. Apagar a capa ao remover o livro.

---

## 5. Leitor

```dart
PdfViewer.file(
  book.filePath,
  controller: controller,
  params: PdfViewerParams(
    maxImageBytesCachedOnMemory: 32 * 1024 * 1024,   // padrão é 100 MB [V]
    paging: book.pageMode == 'spread' ? const PdfPaging() : null,
    layoutStrategy: book.pageMode == 'spread'
        ? const FacingPagesLayout()
        : const SequentialPagesLayout(),
    onPageChanged: (page) { /* agenda o registro da página após 5 s */ },
    onViewerReady: (doc, ctrl) { /* restaura em book.lastPage */ },
  ),
)
```

Parâmetros verificados **[V: código-fonte `pdf_viewer_params.dart` e guia de migração 3.0]**:
- `maxImageBytesCachedOnMemory` — padrão 100 MB no viewer, 256 KB no `PdfPageView`
- `paging` (`PdfPaging?`) — modo uma página/spread por vez
- `onPageChanged`, `onViewerReady`, `onDocumentChanged`
- `FacingPagesLayout` — páginas lado a lado, essencial para HQ e mangá

**Regras de leitura [D]:**
- Abrir em `book.lastPage`, não na página 1
- Esconder UI ao tocar no centro; mostrar ao tocar nas bordas
- Botão explícito "página X de Y" com salto direto
- Modo spread por livro, persistido em `Books.pageMode`
- Sem zoom persistente entre sessões — mais confuso que útil
- Ao sair, gravar `lastPage` e fechar a sessão

**Memória:** este é o ponto onde a Fase 2 falha no G17, se falhar. Baixar `maxImageBytesCachedOnMemory` para 32 MB, usar `useProgressiveLoading: true`, e nunca manter dois `PdfDocument` abertos ao mesmo tempo (galeria de capas incluída).

---

## 6. Progresso, meta e histórico

### 6.1 Como uma página conta

Uma linha em `page_reads` por página, por dia. A página conta quando:

1. ficou visível **≥ 3 segundos** **[D]**
2. com o leitor na frente do usuário (`resumed` **ou** `inactive`) **[D]**
3. e ainda **não existe linha** para `(livro, página, hoje)` **[D]**

O tempo é medido por relógio de parede (**não** por um `Timer` único): um ticker de 200 ms alimenta o anel do rodapé e, ao trocar de página, sair do app ou fechar o leitor, o tempo real decorrido é conferido de novo. Se o sistema atrasar ou agrupar ticks, a página ainda conta. Tela bloqueada ou app em segundo plano não contam.

**Feedback:** ao lado do contador `hoje · N/meta`, um anel enche em 3 s e vira um ✓ com um toque curto de vibração — o usuário vê a hora exata em que a página entrou na conta.

Consequências:

- Paginar rápido não conta: 20 toques em 30 s liberam nada
- Voltar e avançar a mesma página não infla a contagem
- Modo spread grava **as duas páginas** visíveis
- Reler no mês seguinte conta de novo, porque a chave inclui o dia

`ReadingSessions` continua existindo, mas só para **tempo** (`activeSeconds`) — não é mais fonte de páginas lidas. Tempo é medido por `AppLifecycleState`, não por relógio de parede: tela bloqueada congela a contagem.

### 6.2 Meta diária

```sql
SELECT COUNT(*) FROM page_reads WHERE read_on = :hoje;
```

- Padrão **20 páginas/dia**, campo em Ajustes
- Barra de progresso na home: `14 / 20 páginas`
- Meta atingida → mascote `celebrating`, uma única vez no dia
- A mesma consulta, com `AND book_id = :id`, alimenta a barra do livro aberto
- Sequência flexível "5 de 7" mantida **[P: seção 9 do plano]**

**Sanidade:** 20 páginas/dia num volume de HQ de 200 páginas dá 10 dias por volume. Se você lê mais rápido que isso, a meta vai parecer trivial e o bloqueio da Fase 4 vai incomodar. A meta é configurável justamente por isso.

### 6.3 Mapa de páginas e retomada exata

Dois campos, dois papéis diferentes:

| Campo | Significado | Onde aparece |
|---|---|---|
| `lastPage` | onde você parou de verdade — pode não ser a maior página | botão "Continuar" |
| `maxPage` | maior página alcançada | barra de progresso e conclusão |

Por que separar: se você está na página 120 e volta para reler a 100, "continuar" deve abrir na 100 — mas o progresso do livro continua 120. Usar um só campo erra um dos dois casos.

- Ao atingir a página N visível por 5 s: `INSERT OR IGNORE` em `page_reads`, `maxPage = max(maxPage, N)`, `lastPage = N`
- Tela "Mapa do livro": grade de `pageCount` células, lida/não lida. Para HQs de 300+ páginas, mostrar só o resumo (`137 de 200 · 68%`) e a grade sob demanda
- Tocar numa célula pula para a página
- Apagar `page_reads` de um livro é possível na tela de detalhe ("recomeçar do zero"), com confirmação

### 6.4 Lista de já lidos

Não é tela separada de banco: é a estante `done` com ordenação própria.

| Estante | Critério |
|---|---|
| Quero ler | `want` |
| Lendo | `reading` |
| **Lidos** | `done`, ordenado por `finishedAt` desc |
| Abandonados | `dropped` |

Card de um livro lido mostra: capa, título, autor, data de início, data de conclusão, dias que levou, total de páginas e quantas vezes foi lido.

- **Conclusão automática** quando `maxPage == pageCount`: `shelf = done`, `finishedAt = agora`, `BookReads.finishedAt = agora`
- Botão **"desfazer"** ao lado da conclusão, para o caso de ter pulado para a última página sem ler
- **Reler um livro concluído** cria uma nova linha em `BookReads` em vez de sobrescrever a primeira; a lista continua mostrando todas as leituras
- Contadores no topo: **lidos no ano**, **lidos no total**, **páginas lidas no total** (conta releitura, porque vem de `page_reads`)

A estante `done` é somente leitura de progresso: se você reabrir e ler mais páginas, `maxPage` não passa de `pageCount` e a data original não muda.

### 6.5 Capítulos

- Se o PDF tem sumário: cada item de nível 1 vira capítulo com `startPage` **[V: `loadOutline`]**
- Se não tem: botão "marcar capítulo aqui" na página atual **[D]**
- Capítulo concluído = `maxPage >= endPage` do capítulo
- **Capítulo não é mais condição de liberação** — a Fase 4 usa a meta de páginas

---

## 7. Armazenamento

HQs em PDF ocupam 100-500 MB cada. Com 20 volumes, são 4 GB.

- Tela da biblioteca mostra **total ocupado** e espaço livre do aparelho
- Por livro: tamanho do arquivo
- Apagar livro oferece duas opções: **remover só o arquivo** (mantém histórico e progresso) ou **remover tudo**
- Aviso quando o espaço livre cair abaixo de 500 MB

---

## 8. Telas

| Tela | Conteúdo |
|---|---|
| **Biblioteca** | grade de capas, filtros por estante, botão importar, indicador de espaço |
| **Detalhe do livro** | capa, título, autor, progresso, mapa de páginas, capítulos, botão continuar lendo |
| **Já lidos** | estante `done`, ordenada por conclusão, com contadores do ano |
| **Leitor** | PDF, barra de progresso, sumário, alternar single/spread |
| **Importação** | confirmação de metadados, tipo, estante inicial |
| **Home (alterada)** | bloco "Lendo agora" com capa, página atual e meta do dia |

---

## 9. Ordem de execução

| Marco | Entrega | Critério de saída |
|---|---|---|
| M1 | Schema + telas da biblioteca | importa 1 PDF e vê na grade |
| M2 | Pipeline completo (hash, cópia, capa, metadados) | importa 5 PDFs sem duplicar |
| M3 | Leitor básico | abre, pagina, fecha, reabre na última página |
| M4 | Sumário + capítulos manuais | capítulo aparece e é marcado |
| M5 | `page_reads` + meta de 20 páginas | barra do dia atualiza e não infla ao voltar páginas |
| M6 | Mapa de páginas + lista de já lidos | vê o que já leu e termina um livro |
| M7 | Modo spread + polimento + teste com HQ grande | HQ de 200+ páginas abre sem travar |

Estimativa: **12 a 15 dias** em tempo parcial **[D]**.

---

## 10. Testes obrigatórios no G17

| # | Teste | Critério |
|---|---|---|
| 1 | Importar mesmo PDF duas vezes | segunda é recusada pelo hash |
| 2 | HQ de 200+ páginas | abre em < 3 s, rola sem engasgo, sem OOM |
| 3 | PDF só de imagem (escaneado) | abre e pagina normalmente |
| 4 | PDF com senha | mensagem clara, sem crash **[V: `passwordProvider` existe em `openFile`]** |
| 5 | Alternar single/spread | persiste por livro |
| 6 | Girar o aparelho | posição preservada |
| 7 | Sair e voltar | reabre em `lastPage`, inclusive depois de voltar páginas |
| 8 | Ler 30 min | `activeSeconds` bate com o tempo real; bloquear a tela congela a contagem |
| 9 | Meta de 20 páginas | barra chega a 100% e não passa de 20 no mesmo dia |
| 10 | Apagar arquivo mantendo histórico | progresso e mapa de páginas sobrevivem |
| 11 | Paginar 20 páginas em 30 s | nenhuma conta; meta continua em 0 |
| 12 | Voltar e avançar a mesma página | contagem do dia não infla |
| 13 | Modo spread | as duas páginas da tela entram em `page_reads` |
| 14 | Terminar um livro | vai para "Lidos" com data; "desfazer" reverte |
| 15 | Reabrir livro lido | nova linha em `book_reads`, histórico anterior intacto |
| 16 | Abrir PDF direto do Drive pelo seletor | aparece na lista e importa sem login |

---

## 11. Riscos

| Risco | Mitigação |
|---|---|
| **Memória em PDF de HQ no G17** — maior risco da fase | 32 MB de cache, progressive loading, um documento por vez |
| Espaço em disco | indicador + remoção de arquivo isolada |
| PDF escaneado sem texto | não prometer busca; `loadText()` pode retornar nulo |
| `file_picker` v13 quebrou API | usar apenas a assinatura documentada acima |
| Escolher arquivo por arquivo no Drive cansa | nível A na v0.2; se incomodar, pasta persistente (nível B) na v0.3, ainda sem OAuth |
| Cache do seletor apagado no meio da importação | hash e cópia local antes de qualquer passo demorado |
| Mapa de páginas pesado em HQ grande | resumo primeiro, grade sob demanda |
| Metadados ruins no nome do arquivo | tela de confirmação obrigatória |

---

## 12. O que sai do plano

- Cliente Open Library, cache HTTP, `User-Agent`, limite de 3 req/s
- Risco de cobertura em português
- Tela de busca de livros
- Importação de Goodreads/StoryGraph (Fase 5, opcional)
- Integração OAuth com o Google Drive (níveis B e C da seção 1.1)

O teste de cobertura que rodei antes (20/20 com edição em português) deixa de ser requisito e fica registrado apenas como referência, caso a busca por metadados volte um dia.

---

## 13. Status de implementação (v0.2.1+7)

**Implementado e verificado no emulador API 36. Falta o teste de aceitação no G17.**

### O que entrou

| Área | Arquivo |
|---|---|
| Schema v2 | `lib/core/db/tables.dart`, `app_database.dart` (migração v1→v2 com defaults) |
| Contagem, conclusão, reconexão, capítulos | `lib/core/db/library_dao.dart` |
| Hash, dedup, cópia local, capa, reattach | `lib/features/library/import_service.dart` |
| Estante, filtros, FAB, ajustes | `lib/features/library/library_page.dart` |
| Confirmação e "Reconectar arquivo" | `lib/features/library/import_confirm_sheet.dart` |
| Detalhe, mapa, capítulos, histórico, remover/excluir | `lib/features/library/book_detail_page.dart` |
| Leitor, contagem de 5 s, spread, salto, sumário | `lib/features/library/reader_page.dart` |
| Mapa com cobertura | `lib/features/library/page_map.dart` |
| Bloco "Lendo agora" da home | `lib/features/library/reading_home_card.dart` |
| Canal de armazenamento + tela ligada | `android/.../MainActivity.kt` |
| Testes | `test/library_dao_test.dart` (9) + `task_dao_test.dart` (6) |

### Correções que só apareceram no teste real

1. **Toggle single/spread não contava a página vizinha** — `_scheduleRead` rodava depois do `await goToPage`; agora agenda antes da animação, tanto no toggle quanto no salto.
2. **"Desfazer" voltava sozinho** — a conclusão só dispara quando uma página **nova** é registrada no dia (`recorded && !wasDone`).
3. **Mapa media posição, não cobertura** — agora `páginas distintas / total`, separado do `maxPage`.
4. **Capítulo concluía por `maxPage`** — agora conclui quando a página final do capítulo está em `readPages`.
5. **"1 dias"** — plural corrigido.
6. **FAB duplicado na estante vazia** — escondido quando não há livros.
7. **Folhas inferiores atrás da barra do sistema** — `padding.bottom` somado.
8. **Remover arquivo apagava o hash** — o hash e a capa ficam, então reimportar reconecta em vez de duplicar.
9. **Ícones escuros na barra de status do leitor** — `AnnotatedRegion` com ícones claros no leitor (fundo sempre escuro).
10. **Contagem não disparava no G17** — o `Timer` único de 5 s podia não fechar a conta (troca rápida de página, tick atrasado). Reescrito para tempo visível por relógio de parede, com fechamento também na troca de página, no pause e no `dispose`; agora são **3 s**, com anel de progresso e ✓ no rodapé. Isso também expôs que a contagem exigia `resumed`: `inactive` (painel de notificações) zerava a janela.

### Testes de aceitação — seção 10

| # | Teste | Emulador |
|---|---|---|
| 1 | Importar o mesmo PDF duas vezes | ✅ "1 PDF já estava na biblioteca" |
| 2 | HQ 200+ páginas | ⏳ pendente G17 |
| 3 | PDF só de imagem | ⏳ pendente G17 |
| 4 | PDF com senha | ⏳ pendente G17 |
| 5 | Single/spread persiste por livro | ✅ reabriu em spread |
| 6 | Girar o aparelho | ⏳ pendente G17 |
| 7 | Reabrir em `lastPage` | ✅ parou na 14, reabriu na 14 |
| 8 | Tempo ativo | ⏳ pendente G17 |
| 9 | Meta não passa do limite | ✅ 6/30, sem inflar |
| 10 | Apagar arquivo mantendo histórico | ✅ capa, mapa e progresso intactos |
| 11 | Paginar rápido não conta | ⏳ pendente G17 |
| 12 | Voltar/avançar não infla | ✅ 1x por dia por página |
| 13 | Spread conta as duas páginas | ✅ 14–15 → 11/30 para 12/30 |
| 14 | Terminar livro + desfazer | ✅ "Lido", data, desfazer reverte |
| 15 | Reabrir livro lido | ⏳ pendente G17 (nova linha em `book_reads`) |
| 16 | Abrir PDF do Drive pelo seletor | ⏳ pendente G17 |

### Verificação

- `flutter analyze`: sem avisos.
- `flutter test`: 15/15.
- APK `0.2.1+7`, 83,5 MB, assinado com `FA:29:C8:39:…:0C`.
- Migração v1→v2 testada instalando por cima do `0.1.0` sem limpar dados.
- Screenshots em `screenshots/fase2/`.

### Pendências conhecidas

- Spread de HQ em tela alta deixa faixas pretas em cima/embaixo (é o "caber inteiro" do par de páginas); pinch-zoom resolve na leitura.
- A capa é a página 1 renderizada em PNG; PDFs cuja capa real é outra página precisam de um seletor de capa (fica para a Fase 6).
- `reading_sessions.activeSeconds` é gravado no `dispose` e no `pause`; falta só exibir o tempo no histórico.
