# Fase 8 — Coerência visual (pós-v1.0)

**Objetivo:** deixar as quatro abas com a mesma voz visual — mesmo cabeçalho, mesma barra do sistema, mesmo fundo de papel — sem trocar a identidade que já existia (creme, Fraunces, verde-lenço, âmbar).

**Status:** entregue na `1.3.0+17` (08/12/2026), seguida dos patches `1.3.1+18`, `1.3.2+19` e `1.4.0+20` (seções 7–9). Nenhuma dependência nova.

## 1. O que a auditoria encontrou

| Onde | Problema |
|---|---|
| Barra de status | branca em telas sem `AppBar` (Projetos, Biblioteca, Foco) e no leitor; ícones claros sumiam no papel creme em algumas rotas |
| Cabeçalhos | cada aba tinha um desenho próprio: Tarefas com etiqueta + data, Biblioteca com outra etiqueta, Projetos e Foco com `AppBar` de título simples |
| Projetos | dois caminhos para criar projeto: o `FAB` "Novo projeto" e um botão dentro do estado vazio |
| Humor da revisão | emoji (`😞 … 😄`) como ícone de interface, contra a regra de não usar emoji na UI |
| Foco | botão cinza desabilitado "Falta permissão" — parecia erro, não orientação |
| Fundo | brilho radial só em Tarefas e Biblioteca; Projetos e Foco ficavam chapados |

## 2. O que mudou

| Item | Como ficou |
|---|---|
| `PageHeader` | novo `lib/core/ui/page_header.dart` com etiqueta em caixa alta, título em Fraunces e uma linha de apoio; ações alinhadas à direita no mesmo lugar nas quatro abas |
| Etiquetas | Tarefas = saudação ("Bom dia"); Biblioteca = "Biblioteca"; Projetos = "Seu plano"; Foco = "Modo foco" |
| Projetos e Foco | sem `AppBar`: o cabeçalho editorial ocupa o topo e as ações (caixa de entrada, histórico, atualizar) ficam dentro dele |
| `PageGlow` | novo `lib/core/ui/page_glow.dart`; mesmo radial, com dois tons: verde em Tarefas/Projetos e âmbar em Biblioteca/Foco |
| Barra do sistema | `MaterialApp.builder` aplica um único `SystemUiOverlayStyle` a todas as rotas (ícones escuros no claro, claros no escuro, barra de navegação na cor do papel) + `appBarTheme.systemOverlayStyle` para as subpáginas |
| Humor | `moodIcon()` devolve ícones Material (`sentiment_*`); usado nas fichas da revisão, no resumo da home e no histórico |
| Foco | o botão desabilitado virou uma caixa informativa com cadeado: "Falta liberar as permissões acima para começar." Quando a meta é cumprida, vira check com "Meta de hoje cumprida — o foco fica livre." |
| Projetos | o CTA duplicado do estado vazio foi removido; o `FAB` é o único caminho |
| Biblioteca | o `_LibraryGlow` local saiu; a tela usa o `PageGlow` compartilhado |

## 3. O que ficou de fora (de propósito)

- **AppBar em subpáginas** (Ajustes, Revisão, detalhe de projeto/livro, caixa de entrada): continuam com título curto e botão de voltar. É a hierarquia certa para rota empilhada; só herdaram a barra do sistema corrigida.
- **Animação de troca de aba**: na `1.3.0` o `IndexedStack` do shell não animava; o cross-fade de 180 ms entrou na `1.3.2` (seção 8), sem perder o estado das abas.
- **Tipografia**: Fraunces e Public Sans já estavam certas; nenhum ajuste de fonte nesta fase.

## 4. Critérios de aceite

- As quatro abas abrem com o mesmo cabeçalho, mesma margem e ações no mesmo canto.
- Ícones da barra de status legíveis no claro e no escuro, inclusive em rotas sem `AppBar`.
- Nenhum emoji como ícone de interface.
- Toque mínimo de 48 dp e contraste preservados; `disableAnimations` continua respeitado.
- `flutter analyze` limpo e **51/51** testes verdes.

## 5. Verificação

Emulador API 36, release x86_64 (versionCode 4017), claro e escuro: cabeçalho e brilho coerentes em Tarefas, Projetos, Biblioteca e Foco; revisão com as fichas de humor em ícone; Ajustes com a barra de status escura sobre o papel e clara no tema escuro. Screenshots em [`screenshots/fase8/`](../../screenshots/fase8).

APK arm64-v8a: 30.268.645 bytes (versionCode 2017), SHA-256 `0a0894dcc191623f1a1fe0da8f5a7d014bc3b30206652edd598a202e89c1c9bd`; `mapping.txt` em `~/keys/mapping-1.3.0.txt`; assinatura `fa29c839…c270c` (a mesma desde a 0.1.0).

## 6. Custo e prazo

- **R$ 0.** Nada novo instalado; só código de UI.
- **1 dia** em tempo parcial: auditoria, componentes compartilhados, ajustes por aba e verificação no emulador.

---

## 7. Patch `1.3.1+18` — ícone e resumo teimoso

Dois incômodos do uso no celular, resolvidos sem dependência nova.

| Item | Como ficou |
|---|---|
| Ícone | o Flutter azul de exemplo saiu. O ícone agora é o próprio Capi (medalhão de `CapiPainter`) sobre o verde-lenço: `mipmap-anydpi-v26/ic_launcher.xml` com fundo `#2F6F6A` e frente dentro da zona segura de 66 dp, mais os PNGs legados (48–192 px) para Android antigo |
| Reprodutibilidade | `design/icone-capi-1024.png` guarda o medalhão renderizado e `tool/compose_app_icon.py` recompõe todos os mipmaps com Pillow; nada de asset de terceiro |
| Resumo do dia | além de `ongoing`, a notificação leva `FLAG_NO_CLEAR` (`additionalFlags: [0x20]`): launchers que ignoram o `ONGOING_EVENT` no "Limpar tudo" agora respeitam o resumo. Desligar o resumo em Ajustes continua removendo de vez |
| Limite honesto | depois de reiniciar o celular o resumo volta na próxima abertura do app — de propósito, porque nada inicia sozinho no boot |

Verificado no emulador (API 36): `dumpsys notification` mostra `flags=ONGOING_EVENT|NO_CLEAR|...`; com o processo morto (`am kill`), "Limpar tudo" apaga as outras notificações e mantém o resumo (id 9000). O ícone novo aparece no launcher e nos recentes. Screenshots em [`screenshots/fase8/07-icone.png`](../../screenshots/fase8/07-icone.png) e [`08-resumo-teimoso.png`](../../screenshots/fase8/08-resumo-teimoso.png).

APK arm64-v8a: 30.428.925 bytes (versionCode 2018), SHA-256 `78fa354dc688fae382e54fc620ff30755b139d74bd1c27373bc272a8b48e67fc`; `mapping.txt` em `~/keys/mapping-1.3.1.txt`.

---

## 8. Patch `1.3.2+19` — o Capi fala e as abas trocam com fade

O mascote ganhou voz (só texto) e a navegação ganhou o gesto que faltava, sem
dependência nova e sem quebrar a promessa de nada rodar em segundo plano.

| Item | Como ficou |
|---|---|
| Balão | `CapiSpeechBubble` aparece no card do dia, alinhado sob o medalhão, substituindo a linha de apoio por `AnimatedSwitcher` (240 ms; zero com `disableAnimations`) |
| Fala | `CapiController.say()` escolhe uma linha do repertório (`capi_lines.dart`), sem repetir a anterior. `line` guarda o texto e sai sozinho em 6 s |
| Uma por período | cooldown de 6 min: a segunda tentativa devolve `false` e mantém o balão atual. Desligar reações em Ajustes cala o Capi na hora |
| Gatilhos | tarefa concluída na lista, meta diária de leitura (`celebrate`) e carinho no mascote (`pet`) |
| Sem TTS | a fala é sempre texto; nenhum áudio, nenhuma permissão nova |
| Cross-fade | o `IndexedStack` deu lugar a um `Stack` com as 4 páginas montadas e `AnimatedOpacity` de 180 ms. A aba escondida fica em `IgnorePointer`, `ExcludeSemantics` e `TickerMode(enabled: false)`; estado, rolagem e filtros continuam preservados |
| Movimento reduzido | com `disableAnimations`, tanto o balão quanto a troca de abas usam duração zero |

Verificado no emulador (API 36): completar uma tarefa mostra a fala no card, a
segunda conclusão no mesmo período não troca o texto, e a troca de abas
mantém a posição da lista. Screenshot em [`screenshots/fase8/09-capi-fala.png`](../../screenshots/fase8/09-capi-fala.png).

APK arm64-v8a: 30.428.921 bytes (versionCode 2019), SHA-256 `b12c02b3c0becb6a0bbceb5b5340a9d909b8f9e873569f6e683c58e5ac94d321`; `mapping.txt` em `~/keys/mapping-1.3.2.txt`.

---

## 9. `1.4.0+20` — o Capi vira cabeçalho

A escala do mascote e o fecho do dia, tirados do mockup de referência (o gato
rosa): o mesmo rosto em escalas diferentes, um acento por estado e uma decisão
por tela. Sem dependência nova.

| Item | Como ficou |
|---|---|
| Sem moldura | `CapiPortrait(framed: false)` desenha o Capi solto e recortado pela caixa, para escalas grandes; o medalhão circular continua nas escalas pequenas |
| Humor fixo | `CapiPortrait(mood: ...)` força uma expressão sem tocar no `CapiController`; o dia fechado usa o rosto feliz |
| Card do dia | o medalhão de 92 px virou retrato de 152 px (132 em telas estreitas) no canto do card, sangrando um pouco para fora; o texto termina antes do rosto e o número do dia subiu para 32 px |
| Dia fechado | com todas as tarefas de hoje concluídas, o título vira "Tudo feito", a barra fica âmbar, o Capi aparece feliz e um único CTA abre o editor já preenchido com amanhã, 9 h |
| Meta de leitura | ao bater a meta, o check vira o mesmo rosto feliz e o título sobe para a serifa; o play do livro continua sendo a única ação |
| Estado vazio | o Capi do estado vazio também perdeu o medalhão, para manter a continuidade |
| Planejar amanhã | `showTaskEditor(initialDueAt:)` abre a folha com a data preenchida; ignorado ao editar uma tarefa existente |
| Movimento reduzido | o retrato continua estático com `disableAnimations` |

Verificado no emulador (API 36): o retrato de 152 px sangra no canto sem encostar no texto; em 320 dp e fonte 150% o card cresce e o CTA quebra em duas linhas, sem corte; "Planejar amanhã" abre o editor com a data de amanhã já escolhida; claro e escuro mantêm o contraste do pelo sobre o card. A meta de leitura batida foi conferida com um livro de teste no banco (meta 1, duas páginas lidas): o check deixou de existir e o mesmo rosto feliz ocupa o lugar, com a barra âmbar cheia nos dois temas. Screenshots em [`screenshots/fase8/10-capi-hero.png`](../../screenshots/fase8/10-capi-hero.png), [`11-dia-fechado.png`](../../screenshots/fase8/11-dia-fechado.png) e [`12-meta-batida.png`](../../screenshots/fase8/12-meta-batida.png).

APK arm64-v8a: 30.429.033 bytes (versionCode 2020), SHA-256 `4d2ada042c3184563d9bf704cdff1bafcef3261bb13ae9d576096819560bf7e6`; `mapping.txt` em `~/keys/mapping-1.4.0.txt`.

