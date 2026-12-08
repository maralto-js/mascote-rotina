# Fase 6 — Polimento e release (v1.0)

**Objetivo:** transformar o app que funciona no app que você usa 14 dias seguidos sem desativar nada.

**Duração:** 1 semana.

**Critério de saída:** APK assinado, acessível, com backup funcionando, instalado no aparelho e usado por 14 dias sem desinstalar.

Legenda: **[V]** verificado em fonte oficial · **[D]** decisão de engenharia · **[P]** herdado do plano original, não reconferido.

---

## 1. Backup — o item mais importante da fase

Tudo vive no banco local. Se o celular quebrar ou você trocar de aparelho, **tudo se perde** — tarefas, histórico de leitura, mapa de páginas, revisões.

Solução sem nuvem e sem custo **[D]**:

| Ação | Como |
|---|---|
| **Exportar** | `VACUUM INTO` gera cópia consistente do SQLite em arquivo temporário; abre o seletor do sistema para salvar (pode ser no Drive) |
| **Importar** | seletor do sistema escolhe o arquivo; valida `schemaVersion`; substitui o banco; reinicia o app |
| **Automático** | lembrete mensal "fazer backup" com ação direta |
| **Escopo** | só o banco (tamanho na casa dos KB/MB). **Os PDFs não entram** — o original já está no Drive |

Regras:
- Exportar **nunca** sobrescreve o arquivo anterior sem avisar: nome com data (`mascote-2026-12-04.db`).
- Importar exige confirmação dupla: "isto substitui tudo que está no app".
- Antes de importar, o app guarda o banco atual como `pre-import.db`, para desfazer.
- `VACUUM INTO` é preferível a copiar o `.sqlite` com o app aberto: garante arquivo íntegro mesmo com escrita em andamento **[D]**.

---

## 2. Acessibilidade

| Item | Meta | Como verificar |
|---|---|---|
| Contraste | ≥ 4,5:1 em texto normal | Accessibility Scanner |
| Alvo de toque | ≥ 48 dp | scanner |
| Fonte | 100% a 200% sem corte | Ajustes → fonte do sistema no máximo |
| TalkBack | todo controle com rótulo; Capi com `Semantics(label: 'Capi, <estado>', image: true)` | TalkBack ligado, percorrer as telas |
| Cor | nenhuma informação só por cor | mapa de páginas tem legenda e contagem |
| Movimento | "reduzir animações" desliga controllers | Ajustes do app + opção do sistema |
| Foco | ordem de foco lógica, sem armadilha | teclado/switch |

Rodar o **Accessibility Scanner** do Google em cada tela **[P]**.

---

## 3. Tema e tipografia

- Tema claro e escuro com **tokens**, não cores soltas no código.
- Paleta do Capi define o tom: creme `#FBF6EE` no claro, `#1C1917` no escuro, verde-petróleo `#2F6F6A` como cor de destaque.
- **Nada de fonte padrão sem decisão:** usar uma família com boa legibilidade em tela pequena, empacotada no app (sem download em runtime).
- Números tabulares onde há contagem (`14 / 20`), para não "pular" ao atualizar.
- Tamanhos em `sp`, espaçamento em múltiplos de 4.

---

## 4. Performance

Metas medidas no G17, não estimadas:

| Métrica | Meta | Como medir |
|---|---|---|
| Abertura fria | < 2 s até a home utilizável | cronômetro + `flutter run --profile` |
| Rolar a biblioteca | sem frame acima de 16 ms perceptível | DevTools performance overlay |
| Abrir HQ de 200 páginas | < 3 s | teste da Fase 2 |
| Memória lendo PDF | < 250 MB | DevTools memory |
| Bateria em 30 min de leitura | < 8% | medidor do Android |
| APK release | < 60 MB | tamanho do arquivo |

Se estourar: primeiro cortar partículas e sombras; depois reduzir cache de imagem; **nunca** cortar a respiração do mascote ou a animação de transição de tela.

---

## 5. Assinatura e tamanho

```bash
flutter build apk --release --split-per-abi
```

- `minifyEnabled` e `shrinkResources` ligados no release.
- Um APK por ABI: instale o `arm64-v8a`, que é o do G17.
- `versionCode` incrementa a cada build distribuído; `versionName` segue `1.0.0`.
- Guardar o `mapping.txt` do R8 junto com a keystore — sem ele, stack trace de crash vira ilegível.

Checklist de assinatura:

| Item | Critério |
|---|---|
| Keystore | existe, com duas cópias (feito na Fase 0) |
| `key.properties` | fora do git |
| APK assinado | `apksigner verify` passa |
| Instalação limpa | desinstalar e instalar o APK novo funciona |
| Atualização | instalar por cima mantém os dados |

---

## 6. Distribuição

| Item | Valor |
|---|---|
| Play Store | **não** — custa US$ 25 |
| Android Developer Console (distribuição limitada) | **grátis**, até **50 aparelhos** **[V]** |
| Registro | nome do pacote + SHA-256 da chave de assinatura |
| Instalação | APK direto, ADB ou fluxo avançado |

**[D]** Registrar o app na conta limitada mesmo distribuindo só para você. É grátis e evita surpresa quando a verificação de desenvolvedor se expandir.

---

## 7. Checklist final

| # | Item | Critério | Status |
|---|---|---|---|
| 1 | Backup exporta e importa | banco restaurado em aparelho limpo | feito (0.5.0) |
| 2 | TalkBack | todas as telas percorríveis | rótulos no código; falta a varredura no aparelho |
| 3 | Fonte 200% | nada cortado, nada sobreposto | feito (0.7.0) |
| 4 | Tema escuro | contraste aprovado no scanner | contraste calculado (≥ 4,5:1); scanner falta |
| 5 | Abertura fria | < 2 s | 1,11 s no emulador |
| 6 | Modo avião | tudo funciona, exceto IA | por construção: o app não usa rede |
| 7 | Reiniciar o celular | lembretes continuam | feito: alarme e backups sobreviveram ao `adb reboot` |
| 8 | 14 dias de uso | nenhuma notificação desativada por você | começa agora |
| 9 | APK atualizado por cima | dados preservados | feito: tarefa sobreviveu ao `adb install -r` |
| 10 | `flutter analyze` | zero erro, zero warning relevante | limpo |
| 11 | Testes | suíte inteira verde | 39/39 |
| 12 | Registro no Developer Console | pacote + SHA-256 registrados | pendente |

---

## 8. Riscos

| Risco | Mitigação |
|---|---|
| Perder dados por não ter backup | exportação + lembrete mensal + `pre-import.db` |
| Perder a keystore | backup em dois lugares desde a Fase 0 |
| UI quebrar com fonte grande | testar 200% antes de considerar pronto |
| Bateria piorar no uso real | medir 30 min antes e depois de cada otimização |
| APK grande demais | `split-per-abi` + R8 |
| "Funciona no emulador" | todo aceite é no G17 físico |

---

## 9. Status da fase

### Entregue em 0.5.0 — backup

| Item | Como ficou |
|---|---|
| Exportar | `VACUUM INTO` gera a cópia consistente; o seletor do sistema salva no Downloads ou no Drive. Nome `mascote-AAAA-MM-DD-HHMMSS.db`, nunca sobrescreve |
| Importar | seletor do sistema, validação nativa e confirmação dupla (detalhes do arquivo + "substituir agora") |
| Cópia de segurança | antes de trocar, o Dart faz `VACUUM INTO pre_import.db`; a UI ganha "Voltar ao banco anterior" |
| Validação | cabeçalho SQLite, limite de 64 MB, `user_version` entre 1 e 4, `quick_check = ok` e presença das tabelas do app |
| Falha | qualquer erro descarta o temporário e mantém o banco atual; nada é trocado sem validação |
| Reinício | depois da troca o app fecha e abre sozinho para carregar o banco novo |
| Escopo | só o banco (KB/MB); PDFs continuam no Drive/armazenamento |
| Tela | "Ajustes" (engrenagem na home): backup, versão do app e do banco |

Verificado no emulador (API 36):

1. Exportar → arquivo de 112 KB no Downloads, `user_version=4`, `quick_check=ok`, tarefas presentes.
2. Criar tarefa depois do backup e importar → app reinicia e a tarefa desaparece.
3. "Voltar ao banco anterior" → app reinicia e a tarefa reaparece.
4. Arquivo de texto com extensão `.db` → "Este arquivo não é um backup do Mascote." e banco intacto.
5. Cópia com `user_version=99` → "Backup de uma versão incompatível do app." e banco intacto.
6. `import_pending.db` nunca fica para trás em caso de erro.

### Entregue em 0.6.0 — notificações

| Item | Como ficou |
|---|---|
| Lembrete de tarefa | `flutter_local_notifications` 23 + `timezone`; data/hora local convertida para UTC e agendada com `AndroidScheduleMode.inexactAllowWhileIdle` (sem `SCHEDULE_EXACT_ALARM`) |
| Ações | "Anotar" abre a captura, "Adiar 10 min" reagenda a tarefa e o alarme, toque abre o editor |
| Reancoragem | `syncTasks` a cada abertura reagenda os lembretes futuros e cancela os órfãos (concluída, excluída, sem data) |
| Backup mensal | dia 1 de cada mês, 10h, ids 9001–9006; a ação abre Ajustes |
| Permissão | pedida depois do primeiro frame; card "Lembretes" em Ajustes mostra o estado e explica como liberar |
| Release | `compileSdk 37` (exigido pelo plugin) e `res/raw/keep.xml` para o ícone não ser removido pelo *resource shrinking* |

Verificado no emulador: notificação dispara com o app fechado, adiar soma 10 min e cria alarme novo, "Anotar" abre a captura, 5 lembretes de backup agendados (jan–mai/2027, 10:00), diálogo de permissão e card em Ajustes.

### Entregue em 0.7.0 — acessibilidade

| Item | Como ficou |
|---|---|
| Contraste | tokens do tema claro corrigidos (`amber` `#8A5720`, `done` `#6F5E4F`); pior caso 4,82:1 sobre `surfaceAlt` (antes 3,13:1) |
| Alvo de toque | toggle de tarefa 44 → 48 dp; botões e itens de lista já passavam de 48 |
| TalkBack | `Semantics` no Capi com o estado do dia (`Capi, 2 de 5 concluídas hoje`), toggles com "Concluir/Reabrir", tooltips nos três menus de contexto |
| Fonte 200% | home, editor, projetos, biblioteca, foco, detalhes do livro, leitor e revisão conferidos sem corte; cabeçalhos que não cabiam em linha agora empilham (`MAPA DO LIVRO`, `CAPÍTULOS`) e os três números da revisão viram uma linha por número |
| Movimento | opção do app já desliga controllers; `prefers-reduced-motion` do sistema respeitado |

### Entregue em 0.8.0 — tema e performance

| Item | Como ficou |
|---|---|
| Fontes | Public Sans (texto) e Fraunces (títulos) empacotadas no APK, sem download em runtime |
| Tokens | toda cor vem de `AppColors`; claro e escuro usam os mesmos nomes, sem literal nas telas |
| Números | `tabular()` nos contadores (hoje, meta, foco, revisão) para não "pular" ao atualizar |
| Tamanhos | `fontSize` só no `TextTheme` (as exceções são os selos de 9–10 sp dentro da capa, proporcionais ao PDF, e o emoji do humor) |
| Abertura fria | **1,11 s** (mediana de 3, release, emulador API 36) — meta < 2 s |
| Quadros | UI thread `p90` entre **1,2 e 3,4 ms** na home, biblioteca e leitor — bem abaixo dos 16,7 ms |
| Raster | `p90` de 27–54 ms **no emulador**, que usa SwiftShader (GPU por software); não representa aparelho real |
| APK | 86,7 MB no formato "gordo" (3 ABIs); `--split-per-abi` no release 1.0 deixa ~29 MB por ABI |

Medido com um `FrameTiming` temporário em build profile (removido antes do commit), 3 s por janela: p50/p90 de `totalSpan`, `buildDuration` e `rasterDuration`. A meta de bateria em 30 min de leitura e a rolagem em 60 fps só podem ser conferidas no aparelho real, no uso de 14 dias.

### Entregue em 1.0.0 — release

| Item | Como ficou |
|---|---|
| Build | `flutter build apk --release --split-per-abi`: `armeabi-v7a` 26,0 MB · `arm64-v8a` 30,2 MB · `x86_64` 31,8 MB (o "gordo" era 86,7 MB) |
| APK publicado | `apk/mascote-rotina-1.0.0.apk` (arm64-v8a), SHA-256 `0bb754f611ae74003282c8ffdd5425a93e404301c4557de8154d8b589b7098cb` |
| Assinatura | `apksigner verify` ok nos dois APKs testados; certificado `CN=Mascote Rotina`, SHA-256 `fa29c839…c270c`, a mesma desde a 0.1.0 |
| `mapping.txt` | 6,7 MB do R8 copiado para junto da keystore, fora do git (`~/keys/mapping-1.0.0.txt`) |
| Instalação limpa | desinstalar e instalar o APK x86_64 no emulador → abre na home vazia, sem erro |
| Atualização | `adb install -r` por cima manteve a tarefa criada antes; versão exibida em Ajustes: 1.0.0 |
| Colisão de debug | APK de release não instala sobre build debug (assinaturas diferentes) — esperado; desinstalar antes |

Ainda falta, e só o aparelho real responde: varredura do TalkBack e do Accessibility Scanner, 30 min de leitura medindo bateria, rolagem a 60 fps e os 14 dias de uso sem desativar notificação. O cadastro no Developer Console também fica pendente (é grátis, mas exige a conta).

### Entregue em 1.1.0 — teclado no editor e resumo do dia

| Item | Como ficou |
|---|---|
| Editor com teclado | a folha inteira sobe com `AnimatedPadding` em `showTaskEditor` (inset do teclado) e a altura máxima desconta o mesmo inset (`0,92 × tela − teclado`); o rodapé ficou com `12 + borda segura`, sem somar o inset duas vezes. "Adicionar tarefa" e as opções de Quando/Repetir ficam inteiros acima do teclado |
| Resumo do dia | notificação fixa id **9000**, canal `daily` ("Resumo do dia"), importância padrão **silenciosa** (`silent`, `playSound: false`, `enableVibration: false`), `ongoing`, `autoCancel: false`, `onlyAlertOnce`, `showWhen: false`; ação "Anotar" abre a captura e o toque abre Tarefas |
| Texto | título "N tarefas para hoje" / "1 tarefa para hoje" / "Tudo feito hoje ✓" / "Dia livre por aqui"; corpo "N atrasadas · Leitura: X de Y páginas" com "· meta batida" quando X ≥ Y. Função pura `summaryFor` + `taskCountsFor`, cobertas por teste |
| Atualização | `AppShell` assina `database.tableUpdates()` com debounce de 900 ms e recompõe no bootstrap e no `resumed`; concluir tarefa, criar tarefa ou ler página atualiza o cartão em ~1 s |
| Ajustes | `SwitchListTile` "Resumo do dia" no card Lembretes, preferência `daily_summary` (padrão ligado) com `InsertMode.insertOrIgnore` no `beforeOpen` (banco v4, sem migração) |
| Privacidade/custo | sem serviço em segundo plano: a notificação só é reescrita com o app aberto; após reiniciar o aparelho ela volta na próxima abertura (nada inicia sozinho) |

Verificado no emulador (API 36, release x86_64): teclado aberto com todas as opções e o botão visíveis; resumo no topo da gaveta com "2 tarefas para hoje / 1 atrasada · Leitura: 0 de 20 páginas"; concluir tarefa mudou para "1 tarefa para hoje" em ~4 s; alternar o switch em Ajustes remove/recria a notificação; "Anotar" abriu a captura; `flutter analyze` limpo e **43/43** testes.

Builds: `armeabi-v7a` 26,0 MB · `arm64-v8a` 30,2 MB · `x86_64` 31,8 MB. APK publicado `apk/mascote-rotina-1.1.0.apk` (arm64-v8a, versionCode 2015), SHA-256 `1507965c16d56923cfc5a9175fcd19f92b1dc95b12fc9ba14a4f9cc03d3f6b8c`; `mapping.txt` em `~/keys/mapping-1.1.0.txt`; assinatura `fa29c839…c270c` (a mesma desde a 0.1.0).
