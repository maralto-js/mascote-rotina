# mascote_rotina

[English](README.en.md) · [Português](README.md)

App Android pessoal de rotina: tarefas, lembretes, biblioteca de PDFs/HQ com meta diária de leitura e um mascote capivara (Capi) desenhado 100% em vetor Flutter.

Tudo roda no aparelho, sem conta, sem nuvem e sem serviço pago. Os PDFs entram pelo seletor do sistema (inclui Google Drive via SAF).

## Demonstração

[![Seis telas reais do app: tarefas, modo foco, leitura, revisão, fim do dia e Capi](docs/demo/mascote-01.jpg)](docs/demo/mascote-demo.mp4)

Vídeo de 15 s com seis telas reais do app usando dados de exemplo. [Abrir o vídeo](docs/demo/mascote-demo.mp4) · [Case no portfólio com player](https://maraltostudios.pages.dev/pt/work/mascote/) · [Repositório público](https://github.com/maralto-js/mascote-rotina)

## Estado

| Versão | Fase | Conteúdo |
|---|---|---|
| `0.1.0+5` | 0 e 1 | tarefas, tema claro/escuro, Capi em perfil e Capi vivo |
| `0.2.1+7` | 2 | biblioteca, importação por PDF, leitor, meta diária, mapa de páginas |
| `0.3.0+8` | 3 | projetos, caixa de entrada, revisão semanal, prioridades e projeto parado |
| `0.4.0+9` | 4 | modo foco: bloqueio de apps até a meta do dia, passe de 5 min e histórico de sessões |
| `0.5.0+10` | 6 (parcial) | ajustes + backup do banco: exportar, importar com validação e voltar ao banco anterior |
| `0.6.0+11` | 6 (parcial) | notificações: lembrete de tarefa, adiar 10 min, anotar pela notificação e backup mensal |
| `0.7.0+12` | 6 (parcial) | acessibilidade: contraste 4,5:1, toque de 48 dp, rótulos do TalkBack e fonte 200% sem corte |
| `0.8.0+13` | 6 (parcial) | tema e performance: fontes empacotadas, números tabulares, abertura de 1,1 s e UI thread abaixo de 4 ms |
| `1.0.0+14` | 6 | release: APK por ABI (~30 MB), assinatura conferida, `mapping.txt` guardado e checklist da fase fechado |
| `1.1.0+15` | 6 | resumo do dia fixo na barra de notificações (tarefas de hoje, atrasadas e meta de leitura) e editor de tarefa inteiro acima do teclado |
| `1.2.0+16` | 7 | Capi vivo: 5 humores, reações a tarefa concluída/criada e meta de leitura, carinho por toque longo, sono por inatividade e switch em Ajustes |
| `1.3.0+17` | 8 | coerência visual: cabeçalho editorial comum às 4 abas, barra de status única no claro/escuro, brilho de papel por área, humor em ícones e CTAs do Foco/Projetos mais claros |
| `1.3.1+18` | 8 | ícone do app com o Capi (legado + adaptativo) e resumo do dia que sobrevive ao "Limpar tudo" |
| `1.3.2+19` | 8 | balão de fala do Capi (uma fala espontânea por período, sem TTS) e cross-fade de 180 ms na troca de abas |
| `1.4.0+20` | 8 | Capi no cabeçalho: retrato grande no card do dia, "tudo feito" com um CTA para amanhã e meta de leitura com o mesmo rosto |
| `1.5.0+21` | 9 | atalhos `1`–`4` na triagem, `allowBackup=false`, release sem keystore falha de propósito, política de privacidade e auditoria do APK |
| `1.6.0+22` | 10 | aviso 1 h e 30 min antes do horário (ligável em Ajustes), botão de excluir no editor com confirmação e Desfazer |
| **`1.6.1+23`** | **10** | **repetição de verdade: concluir uma tarefa diária, semanal ou mensal cria a próxima ocorrência** |

Screenshots em [`screenshots/fase2/`](screenshots/fase2), [`screenshots/fase3/`](screenshots/fase3), [`screenshots/fase4/`](screenshots/fase4), [`screenshots/fase6/`](screenshots/fase6), [`screenshots/fase7/`](screenshots/fase7) e [`screenshots/fase8/`](screenshots/fase8) — incluindo o resumo do dia na barra, o balão de fala do Capi, o Capi em escala hero, o dia fechado, a meta de leitura batida, o editor com o teclado aberto, os humores do Capi e as quatro abas com o cabeçalho novo.

Cada versão publicada também fica commitada em [`apk/`](apk), com o SHA-256 no índice — dá para baixar direto do repositório sem passar pela release.

## Stack

- Flutter 3.50.1 / Dart 3.14.0 (`package:material_ui/material_ui.dart`)
- Drift (SQLite) com streams direto nos `StreamBuilder`, sem state management externo
- pdfrx 3.2.0 para o leitor
- file_picker 13.4.1 (SAF), crypto 3.0.8 (SHA-256), path 1.9.1
- `compileSdk 37` (exigido pelo `flutter_local_notifications` 23), `targetSdk 36`, AGP 9.3.1, Gradle 9.5.0
- Modo foco: serviço nativo Kotlin (`FocusBlockerService`, foreground `specialUse`), `UsageStatsManager` + `LockOverlayActivity`, ponte `mascote/focus`
- Backup: `VACUUM INTO` no Dart + `BackupBridge` (SAF, validação e troca do banco) na aba Ajustes
- **Notificações**: `flutter_local_notifications` 23 + `timezone`, agendamento inexato (`inexactAllowWhileIdle`, sem `SCHEDULE_EXACT_ALARM`); tudo é reagendado a cada abertura. Tarefa com data e hora avisa no horário, com "Adiar 10 min" e "Anotar", e — desde a `1.6.0` — também 1 hora e 30 minutos antes, em canal silencioso que Ajustes pode desligar. O resumo do dia é uma notificação fixa (id 9000, canal `daily`, silenciosa) reescrita quando o banco muda
- Capi: `CustomPainter` vetorial com 5 humores desenhados no próprio vetor, um `CapiController` (`ChangeNotifier`) para o app inteiro e timers de piscada/orelha/sono; nenhuma dependência nova

## Como rodar

```bash
export JAVA_HOME="$HOME/dev/jdk17"
export PATH="$HOME/dev/bin:$HOME/dev/flutter/bin:$JAVA_HOME/bin:$PATH"

flutter pub get
flutter analyze
flutter test
flutter run
```

Build de release (precisa de `android/key.properties` com a keystore local, que não vai para o repositório):

```bash
flutter build apk --release --split-per-abi
```

Sai um APK por ABI em `build/app/outputs/flutter-apk/`; o `arm64-v8a` (~30 MB) é o que fica em [`apk/`](apk). O `mapping.txt` do R8 vai para junto da keystore, fora do git.

## Estrutura

```
lib/
  app.dart, app_shell.dart        abas Tarefas/Projetos/Biblioteca
  core/db/                        Drift: schema, DAOs, migrações
  core/storage/                   canal nativo (tela ligada, armazenamento)
  core/theme/                     tokens de cor, tipografia, espaçamento
  core/ui/                        cabeçalho editorial e brilho de papel compartilhados
  features/tasks/                 tarefas, cartão do dia, editor
  features/plan/                  projetos, caixa de entrada, revisão, home
  features/library/               estante, importação, detalhe, leitor, mapa
  features/mascot/                Capi vetorial e rig de animação
android/app/src/main/kotlin/      canal `mascote/storage` e keep-screen-on
design/                            arte-fonte do ícone (Capi em 1024 px)
tool/                              scripts de build (ícones do Android)
docs/plano/                       plano completo, fase por fase, e decisões
test/                             testes de DAO, notificações, Capi, atalhos e repetição (74)
```

## Decisões que valem lembrar

- Livros e HQs entram **só como PDF**; nada de CBZ/CBR, nada de API de metadados.
- A página conta após **3 s visíveis**, medida por relógio de parede e fechada também na troca de página, no pause e ao sair. Paginar rápido não conta; o rodapé mostra um anel que enche e vira ✓.
- `page_reads` é a fonte da meta e do mapa (páginas distintas); `books.maxPage` é só a posição de progresso.
- Remover o arquivo mantém capa, mapa e histórico; reimportar o mesmo PDF (SHA-256) reconecta em vez de duplicar.
- O leitor é sempre escuro e força ícones claros na barra do sistema.
- Toda captura cai na **caixa de entrada**; organizar é trabalho da revisão, não do impulso.
- **Projeto = resultado + próxima ação.** Sem próxima ação, o cartão avisa em âmbar no detalhe e na lista.
- **Excluir tarefa** tem dois caminhos: a lixeira no editor (com confirmação e Desfazer) e o swipe para a esquerda na lista; o Desfazer devolve título, notas, data, repetição, projeto e conclusão.
- **Tarefa que repete**: ao concluir, a ocorrência concluída fica no histórico e nasce a próxima — diária soma 1 dia, semanal respeita os dias marcados (sem dias, +7) e mensal mantém o dia, caindo no último dia do mês curto. Atrasada pula para a primeira data depois de agora. Concluir de novo não duplica.
- A revisão é uma por semana (segunda 00:00), com progresso salvo por passo e no máximo 3 prioridades.
- O retrato da revisão é congelado no fechamento: apagar tarefas depois não muda o histórico.
- Projeto parado aparece **uma vez por dia** e só volta depois de 7 dias — o Capi pergunta, não cobra.
- O **resumo do dia** vive numa notificação fixa (id 9000, silenciosa, sem som nem vibração): título "N tarefas para hoje"/"Tudo feito hoje ✓", corpo com atrasadas e "Leitura: X de Y páginas". Atualiza ~1 s depois de qualquer escrita no banco (tarefa, página, meta) e ao voltar para o app; sem serviço em segundo plano, depois de reiniciar o aparelho ele volta na próxima abertura.
- O toque no resumo abre Tarefas; a ação **Anotar** abre a captura. O rodapé do editor de tarefa fica sempre acima do teclado.
- A UI sai toda dos tokens: as abas compartilham `PageHeader` e `PageGlow`; subpáginas mantêm `AppBar` curta com voltar. Emoji não vira ícone de interface — humor da revisão usa `sentiment_*` do Material.
- O **Capi reage** a eventos reais: concluir tarefa (olho em arco), criar tarefa (pensando), bater a meta no leitor (faíscas) e 4 min parado (sono com "z"). Toque longo faz carinho; toque curto ou voltar ao app acorda. O switch em Ajustes desliga as reações sem parar a respiração, e `disableAnimations` deixa a pose estática do humor atual.

O plano detalhado, com custos, riscos e testes de aceitação, está em [`docs/plano/`](docs/plano).

## Privacidade e distribuição

- O que fica no aparelho, cada permissão com o motivo, backup e exclusão: [`docs/PRIVACIDADE.md`](docs/PRIVACIDADE.md).
- Registro do pacote na verificação de desenvolvedor do Android (conta limitada, gratuita): [`docs/plano/Registro-Developer-Android.md`](docs/plano/Registro-Developer-Android.md).
- Desde a `1.5.0` o backup automático do Android está desligado (`allowBackup="false"`): o banco não vai para o Google Drive e a troca de aparelho é pelo backup exportado em Ajustes.
