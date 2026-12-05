# Plano completo: app Android de ajuda pessoal com mascote

*Pesquisado em 3 de dezembro de 2026. Cada afirmação técnica vem com a fonte. O que é decisão minha (e não fato) está marcado como **[Recomendação]**.*

## 1. Resumo da decisão

- **O app:** ajuda você a ler mais livros, lembra de projetos e de tarefas, com um mascote que reage ao que você faz e um modo foco que bloqueia outros apps até você terminar um capítulo.
- **Tecnologia:** Flutter (linguagem Dart). Alternativa: Kotlin nativo (seção 4).
- **Dados:** SQLite no próprio celular, usando a biblioteca Drift. Sem login e sem servidor no começo.
- **Lembretes:** notificações locais agendadas; alarme exato só nos lembretes que precisam de hora certa.
- **Mascote:** Rive (animação com máquina de estados). Começa com imagens fixas e troca depois.
- **Livros:** PDFs que você importa e lê dentro do app; o Open Library entra só para dados e capas, com cache.
- **IA:** camada opcional. Primeiro regras locais (grátis, offline, privado). Depois Gemini via Firebase AI Logic com App Check. **Nunca colocar chave de API dentro do APK.**
- **Distribuição:** APK assinado por você + registro no Android Developer Console (conta de distribuição limitada, sem custo).

## 2. Quanto confiar em cada fonte

- **Oficiais (alta confiança):** developer.android.com, firebase.google.com, ai.google.dev, developers.google.com/ml-kit, docs.flutter.dev, openlibrary.org, planalto.gov.br, mas.owasp.org, ucl.ac.uk.
- **Fontes secundárias (confiança média):** comparativos Flutter x React Native x Kotlin, artigos sobre bancos de dados do Flutter, sites de notícia sobre a verificação de desenvolvedores. Usei só para tendências, nunca para números.
- **Atenção:** os artigos que dizem que Rive é melhor que Lottie para mascotes são, na maioria, de pessoas que vendem serviço de animação Rive. Tratei como opinião interessada. A parte técnica (máquina de estados) foi conferida na documentação do pacote rive.
- **O que eu não consegui verificar:** benchmarks independentes de desempenho, e se o Open Library tem boa cobertura de livros em português do Brasil. Isso vira teste na Fase 2.

## 3. O que o app faz

### Versão 1 (MVP)

1. **Tarefas** com data, hora e repetição, e lembrete por notificação.
2. **Livros:** estantes (quero ler, lendo, lido, abandonei), progresso por página, meta diária de minutos, sequência flexível.
3. **Mascote** na tela inicial reagindo a: tarefa concluída, lembrete, leitura do dia feita, dia sem atividade.
4. **Notificações com ações:** concluir, adiar 10 min, adiar para amanhã.

### Versão 2

- **Projetos** com «próxima ação» e aviso de projeto parado.
- Revisão semanal guiada pelo mascote.
- Anotações e citações por livro.
- Widget na tela inicial (livro atual e tarefas de hoje).
- Exportar e importar backup em arquivo.

Também na Versão 2, a seu pedido: **leitor de PDF** e **modo foco**, que bloqueia outros apps até você concluir um capítulo (seções 8.1 e 8.2).

### Versão 3

- IA: criar tarefa escrevendo frase solta, resumo das suas anotações, sugestão de próximo livro, mensagens do mascote com variação.
- Importar de Goodreads e StoryGraph (CSV).
- Cronômetro de leitura com tela de foco.
- Sincronização entre aparelhos (só se você precisar).

## 4. Tecnologia

**O que as fontes dizem:**

- Flutter e React Native geram app Android e iOS a partir de um código; Kotlin nativo é só Android. [masaischool.com, wrteam.in]
- Kotlin é indicado quando o app é só Android ou precisa de integração profunda com o sistema. [wrteam.in]
- Flutter usa Dart e desenha a própria interface com motor próprio. [rocket.new, masaischool.com]
- Quem não tem Mac deve mirar Android primeiro, com Kotlin, Flutter ou React Native. [masaischool.com]

**[Recomendação] Flutter**, por três motivos:

1. O pacote oficial do Rive (mascote) é feito para Flutter e está ativo (versão 0.14.x no pub.dev).
2. Recarga instantânea da tela (hot reload) acelera muito o ajuste de design.
3. Se um dia você quiser iOS, o código já serve.

**Quando escolher Kotlin + Jetpack Compose:** se você prefere Java/Kotlin, ou quando widgets e alarmes ficarem mais importantes que a interface. Em Flutter, widgets de tela inicial exigem um pouco de código Kotlin ao lado. Os dois caminhos são válidos.

## 5. Dados (como guardar)

- **Offline primeiro:** o banco local é a fonte da verdade; a internet é só um extra. [gtstu.com, artigo sobre Flutter offline-first 2026]
- **Escolha: Drift** (SQLite com tipos seguros). Os artigos de 2026 recomendam sqflite ou Drift e desaconselham Hive e Isar em projetos novos porque o autor original abandonou o Isar e o desenvolvimento do Hive parou. [gtstu.com, dev.to/dataformathub]
- **[Recomendação]** use IDs únicos (UUID) em vez de números 1, 2, 3 desde já: isso evita dor de cabeça se um dia houver sincronização. A fonte gtstu.com destaca a escolha da chave primária como erro comum.

**Tabelas mínimas:**

- `tasks` (id, título, notas, data/hora, repetição, concluída em, project_id)
- `projects` (id, nome, próxima ação, última atividade, status)
- `books` (id, título, autor, páginas, capa, estante, página atual)
- `reading_sessions` (id, book_id, data, minutos, páginas)
- `notes` (id, book_id ou project_id, texto, página)
- `mascot_state` (humor, última interação)

## 6. Lembretes (a parte mais delicada)

Se o lembrete falha, o app perde o sentido. Por isso esta seção é a mais detalhada.

**Regras oficiais do Android:**

- Use alarme exato **só** se uma função do app exige hora precisa; para o resto, alarme não exato. [developer.android.com/training/scheduling/alarms]
- A permissão `SCHEDULE_EXACT_ALARM` não vem concedida em instalações novas que miram Android 13 ou mais; o usuário precisa liberar em «Alarmes e lembretes». [developer.android.com/about/versions/14/changes/schedule-exact-alarms]
- `USE_EXACT_ALARM` é concedida na instalação, mas é destinada a apps de alarme e de calendário. [mesma fonte]
- Antes de agendar, chame `canScheduleExactAlarms()`. Se o usuário revogar a permissão, os alarmes exatos futuros são cancelados. [developer.android.com/training/scheduling/alarms]
- Alarmes repetidos do sistema são sempre não exatos. [mesma fonte] Por isso o app deve **reagendar o próximo** a cada disparo, em vez de depender de repetição do sistema. **[Recomendação]**
- Android 13+ exige permissão de notificações em tempo de execução (`POST_NOTIFICATIONS`). [exemplos em dev.to/mxomasuku e no GitHub do flutter_local_notifications]

**Problemas reais de campo:**

- Há relato de notificações agendadas que ficam não confiáveis com o app fechado em aparelho real. [github.com/MaikuB/flutter_local_notifications, issue 2737]
- Fabricantes (Xiaomi, Samsung, Huawei, OnePlus, Realme) matam alarmes em segundo plano; a saída documentada nos exemplos é pedir isenção da otimização de bateria. [pub.dev, github.com/calcitem/GridTimer]
- Apps de alarme de exemplo declaram `RECEIVE_BOOT_COMPLETED` para reagendar depois que o celular reinicia. [github.com/PDGamerSG/Alarm-App] Confirme no README do pacote flutter_local_notifications como ele trata a reinicialização antes de confiar.

**Estratégia [Recomendação]:**

1. Dois tipos de lembrete: **com hora** (alarme exato, avisando o usuário por que precisa da permissão) e **empurrãozinho** (janela aproximada, para «hora de ler»).
2. Tela de «Saúde dos lembretes» no app: mostra se notificações, alarme exato e bateria estão liberados, com botão que leva às configurações.
3. Ao abrir o app, sempre reconferir e reagendar tudo.
4. Limite diário de notificações e horário de silêncio. Sem isso, o mascote vira incômodo e você desativa o app.

**Permissões do manifesto (todas citadas nas fontes acima):**

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>
```

Observação: `USE_EXACT_ALARM` pode passar por revisão se você publicar na Google Play. Para uso pessoal fora da Play, `SCHEDULE_EXACT_ALARM` com a tela de permissão é o caminho mais honesto. [dev.to/mxomasuku]

## 7. Mascote

**Ferramenta:** Rive. Cada animação (parado, feliz, pensando, dormindo, comemorando) fica em **um arquivo** com uma máquina de estados; o código só muda entradas como `isThinking`. [documentação do pacote rive no pub.dev; exemplos em dev.to/mascotengine e dev.to/uianimation, que são fontes interessadas]

**Lottie** continua bom para animações simples sem lógica; em 2025 o LottieFiles também lançou máquina de estados. [lottiefiles.com/blog] Ou seja, a diferença diminuiu. **[Recomendação]** Rive pelo suporte Flutter, mas não é obrigatório.

**Como começar sem artista:**

1. Fase 1: 5 imagens fixas do mascote (parado, feliz, pensando, dormindo, comemorando) trocadas conforme o estado.
2. Fase 5: trocar por um arquivo `.riv` com a mesma lista de estados.
3. O código do app fala com o mascote por **uma única interface** (`mascot.set(estado)`). Assim, trocar a imagem por animação não mexe no resto.

**Personalidade [Recomendação, apoiada na seção 9]:**

- Tom gentil e curto. Nunca culpa.
- Dia perdido: «Tudo bem. Amanhã a gente retoma.» Nunca «Você falhou».
- Comemora esforço pequeno (10 minutos de leitura contam).
- Fala pouco: no máximo 1 mensagem espontânea por período do dia.

## 8. Leitura

**Fonte de dados dos livros: Open Library API.**

- Limite: 1 requisição por segundo sem identificação; 3 por segundo se enviar `User-Agent` com nome do app e e-mail. [openlibrary.org/developers/api]
- Regras oficiais: guardar respostas em cache e não usar como backend de serviço de alto tráfego. [mesma fonte]
- Tem API de busca e API de capas (por ISBN). [mesma fonte]
- Google Books é alternativa: um pacote de terceiros cita cerca de 1.000 requisições por dia sem chave. [pypi.org/project/book-metadata-mcp, fonte de terceiros; confirme na documentação do Google Books antes de depender]
- **Teste obrigatório na Fase 2:** busque 20 livros que você realmente quer ler (em português). Se a cobertura for ruim, combine as duas fontes e permita cadastro manual.

**Funções que os apps de leitura mais usados oferecem** (para você escolher o que copiar):

- Metas por páginas, minutos ou livros; estatísticas, mapa de calor, sequência de leitura; widgets; importação de Goodreads, StoryGraph, Hardcover e Bookmory. [páginas na App Store de Bookly, Reading Tracker Pro, BookPine, Hardcover, Book Progress; Book Riot; TechCrunch, 25/10/2026]
- Importante: apps como o Bookly **controlam** a leitura; não são leitores de e-book. [App Store, Bookly] Neste plano o seu app também lê: PDFs que você importa (seção 8.1). EPUB fica como ideia futura.

### 8.1 PDFs dentro do app

Você vai baixar PDFs e abrir no app. A biblioteca **pdfrx** (Flutter, sobre o PDFium) cobre isso no Android: abre PDF de arquivo, tem busca de texto, controla a página por código e lê o **sumário do PDF** (também chamado de marcadores ou outline) com `PdfDocument.loadOutline`. [github.com/espresso3389/pdfrx]

Como o app descobre onde cada capítulo começa:

1. Ao importar, o app lê o sumário. Se houver, cada item do nível principal vira um capítulo, com a página inicial.
2. PDFs baixados muitas vezes **não têm sumário**, e PDF escaneado é só imagem. Plano B: na primeira vez você toca na página onde cada capítulo começa, ou escolhe blocos fixos (por exemplo, 15 páginas) ou tempo (por exemplo, 20 minutos). **[Recomendação]** Antes de fechar o design, abra cinco dos seus PDFs e veja quantos trazem sumário; eu não tenho como saber isso daqui.
3. Importação: use o seletor de arquivos do sistema e copie o PDF para a pasta privada do app, assim não precisa de permissão de acesso a todos os arquivos. **[Recomendação]** Confirme o funcionamento no README do plugin de seletor de arquivos que escolher.
4. No banco, guarde: caminho do arquivo, última página lida, lista de capítulos e quais já foram concluídos.
5. O Moto G17 é um celular de entrada: Helio G81, 4 GB ou 8 GB de RAM conforme a versão, Android 15. [notebookcheck.net, gsmarena.com] Não encontrei benchmark do pdfrx nesse aparelho: teste com o seu PDF mais pesado antes de decidir.

### 8.2 Modo foco: bloquear outros apps até terminar um capítulo

**Regra do modo foco [Recomendação]:** a cada dia, os outros apps ficam travados até você concluir a meta (1 capítulo). Capítulo concluído = chegou à última página dele **e** passou um tempo mínimo lendo (sugestão: 20 segundos por página, ajustável), para o app não liberar só porque você rolou a tela. Depois de concluir, tudo é liberado até o dia seguinte.

**Como o Android permite bloquear.** Quase todo app bloqueador da Play Store usa serviço de acessibilidade, mas existe um caminho sem ele. [dev.to/rexa] Os dois:

| | A: acesso ao uso + tela por cima (recomendado) | B: serviço de acessibilidade |
| --- | --- | --- |
| Como detecta o app aberto | Serviço em primeiro plano consulta o `UsageStatsManager` e abre uma tela translúcida por cima do app bloqueado | O sistema avisa o app a cada troca de janela |
| Permissões | `PACKAGE_USAGE_STATS`, `SYSTEM_ALERT_WINDOW`, serviço em primeiro plano | Serviço de acessibilidade, mais «Permitir configurações restritas» (APK fora da Play, Android 13 ou mais) |
| Vantagem | Menos permissões sensíveis; sem o passo de configurações restritas | Detecção por evento; em teoria mais imediata (não medi) |
| Desvantagem | Detecção por consulta periódica pode ter atraso (não medi no G17) | Permissão muito sensível; o Android 15 pede confirmações extras |
| Fontes | dev.to/rexa; developer.android.com (UsageStatsManager) | github.com/Dev-Herni/ClearOS; support.google.com/android/answer/12623953; cleanbrowsing.org |

**[Recomendação]** Comece pelo caminho A. Se a detecção ficar lenta no seu G17, o caminho B vira plano de reserva.

**Por que a tela de bloqueio consegue abrir por cima:** o Android restringe abrir telas a partir do segundo plano, mas libera apps que você autorizou a «exibir sobre outros apps» (`SYSTEM_ALERT_WINDOW`). [developer.android.com/guide/components/activities/background-starts]

**Regras do Android 14 e 15 que afetam o serviço:**

- Todo serviço em primeiro plano precisa declarar um tipo e a permissão correspondente. [developer.android.com/develop/background-work/services/fgs/service-types] O tipo provável aqui é `specialUse`, com uma frase explicando a função no manifesto, como no exemplo do dev.to/rexa. Confirme o nome exato da permissão na página oficial de tipos.
- No Android 15, quem tem `SYSTEM_ALERT_WINDOW` só pode iniciar serviço em primeiro plano a partir do segundo plano se tiver uma janela sobreposta visível. [developer.android.com/about/versions/15/behavior-changes-15] Por isso: **inicie o serviço só quando você toca em «Começar foco» com o app aberto.**
- **Depois de reiniciar o celular, não inicie o serviço sozinho.** **[Recomendação]** Mostre uma notificação «Toque para retomar o foco»; ao tocar, o app abre e inicia o serviço. O Android 15 também restringe alguns tipos de serviço iniciados no boot [developer.android.com/develop/background-work/services/fgs/changes]; não confirmei se `specialUse` entra nessa lista, e esse desenho evita a dúvida.

**Permissões do manifesto (caminho A):**

```xml
<uses-permission android:name="android.permission.PACKAGE_USAGE_STATS" tools:ignore="ProtectedPermissions"/>
<uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE"/>
```

As três primeiras vêm das fontes citadas; a quarta segue o padrão de nome das permissões por tipo, então confirme na documentação.

**Plugins:** existe o pacote `block_app` no pub.dev, mas está na versão 0.0.1 [pub.dev/packages/block_app]; pela Regra 7, não dependa dele. O pacote `usage_stats` ajuda a consultar uso e pedir a permissão [pub.dev/packages/usage_stats], mas o serviço de bloqueio precisa ser código Kotlin seu, dentro da pasta `android/` do projeto Flutter. Isso pesa na escolha da seção 4: o bloqueador, os alarmes e os widgets são todos código nativo. Continuo recomendando Flutter para o resto do app, e você pode revisitar a escolha se o código Kotlin passar do que a interface Flutter ocupa.

**Lista de exceções, sempre liberadas [Recomendação]:** o próprio app, Telefone, Mensagens, Relógio/alarme, Configurações e a tela inicial do celular (launcher). Sem a tela inicial liberada, o bloqueio entra em laço. Um app de referência também trabalha com o modo «tudo, exceto os essenciais». [github.com/Dev-Herni/ClearOS] Você escolhe se WhatsApp e Mapas entram na lista. No Android 11 ou mais o app só «enxerga» os apps que declarar em `<queries>`; isso é necessário para montar a lista na tela de configurações. [pub.dev/packages/usage_stats]

**Saída de emergência [Recomendação]:** botão «Preciso de 5 minutos», com contagem de 60 segundos antes de liberar, limite de 2 por dia e registro. Um bloqueador sem saída acaba desinstalado, não obedecido. [dev.to/rexa] Para a tela não piscar, não relance o bloqueio enquanto ele já estiver na frente. [mesma fonte]

**Limite honesto:** é um freio, não uma tranca. Você pode revogar a permissão, desinstalar o app ou usar o ADB. É de propósito: a ideia é criar atrito, não te prender. Há projetos que usam «Device Owner» via ADB para dificultar a remoção, mas isso pode te trancar para fora do próprio celular; não recomendo para começar. [github.com/warleysr/dechainer]

**Passo a passo no celular (quando o app estiver pronto):**

1. Abra o app, vá em «Saúde do app» e toque em «Liberar acesso ao uso». Vai abrir a tela do sistema; ative o seu app.
2. Toque em «Exibir sobre outros apps» e ative.
3. Permita as notificações.
4. Deixe a bateria do app em «Sem restrições». O caminho dos menus muda conforme o fabricante; o app deve ter um botão que abre a tela certa. [pub.dev, github.com/calcitem/GridTimer]
5. Teste: toque em «Começar foco», volte à tela inicial e tente abrir um app que não esteja na lista de exceções.

**Prompt para o agente de código (copiar e colar):**

```text
Fase 2B do plano. No projeto Flutter, adicione um módulo Android em Kotlin (android/app/src/main) com um serviço em primeiro plano chamado FocusBlockerService, exposto ao Dart por MethodChannel (start, stop, status, setAllowedPackages).
Regras:
1. NÃO usar AccessibilityService.
2. Detectar o app em primeiro plano com UsageStatsManager.queryEvents, em intervalo curto e configurável.
3. Se o app em primeiro plano não estiver na lista de exceções, abrir a LockOverlayActivity (translúcida, singleInstance, excludeFromRecents), com um guarda para não relançar enquanto ela já está na frente.
4. A lista de exceções sempre inclui: este app, a tela inicial (launcher), Telefone, Mensagens, Relógio e Configurações.
5. Declarar foregroundServiceType e a permissão correspondente no manifesto; só iniciar o serviço com o app visível; nunca iniciar no boot.
6. Botão 'Preciso de 5 minutos': contagem de 60 s, máximo 2 por dia, registrado no banco.
7. Citar a página oficial do Android para cada API usada e rodar flutter analyze.
8. Não pedir nenhuma permissão além das listadas no plano.
```

**Testes do bloqueio, no seu G17:**

- Abrir um app bloqueado: medir quanto tempo a tela de bloqueio leva para aparecer e decidir se o atraso é aceitável.
- Alternar rápido entre apps: a tela não pode piscar.
- Reiniciar o celular com o dia travado.
- Tirar o app dos recentes e ligar a economia de bateria.
- Receber uma ligação durante o foco.
- Concluir um capítulo: tudo libera na hora e continua liberado até o dia seguinte.
- Virar a meia-noite e trocar o fuso horário: a meta do dia reinicia no momento certo.

## 9. Ciência do hábito (o que muda no design)

Estudo da University College London (Lally et al., 96 pessoas, 12 semanas):

- O tempo até o hábito virar automático teve **mediana de 66 dias**, com variação de 18 a 254 dias (valores acima de 84 dias foram extrapolados). [ucl.ac.uk, news de 2009; siliconcanals.com]
- **Perder um único dia não afetou materialmente** a formação do hábito; quem foi muito inconsistente não formou o hábito. [ucl.ac.uk]
- Conselho dos autores: definir claramente **o que** fazer e **em que situação**, e repetir. [ucl.ac.uk]

**O que isso vira no app [Recomendação]:**

1. **Sequência flexível:** conta «5 de 7 dias» em vez de zerar no primeiro dia perdido. Um app de leitura já faz algo parecido. [App Store, BookStreak]
2. **Regra «nunca falhar duas vezes»:** depois de 1 dia perdido, o mascote reforça o retorno.
3. **Gatilho concreto:** na configuração o app pergunta «Depois de qual momento do dia você lê?» e agenda o lembrete nesse horário.
4. **Meta pequena para começar** (10 minutos), com aumento opcional.
5. Não prometer «hábito em 21 dias»: é um mito, o estudo mostra meses. [jamesclear.com/new-habit, resumindo o estudo]

## 10. Projetos e tarefas

**Ideias de funções [Recomendação]:**

- **Captura rápida:** botão no widget e ação na notificação para anotar uma coisa em 5 segundos, vai para a Caixa de Entrada.
- **Projeto = uma «próxima ação» escrita.** Projeto sem próxima ação aparece em destaque.
- **Projeto parado:** se ficar X dias sem atividade (você define), o mascote pergunta se continua, pausa ou arquiva.
- **Revisão semanal** de 5 minutos: o que concluiu, o que ficou, o que escolher para a semana.
- **Tarefas recorrentes** (por dia da semana, por mês).
- **Adiar com um toque** (10 min, hoje à noite, amanhã).

## 11. IA

A pergunta tem dois lados: a IA **dentro do app** e a IA que **ajuda a construir** o app.

### 11.1 IA dentro do app, em camadas

**Camada 0: sem IA (comece aqui).** Frases prontas do mascote, escolhidas por regras. Funciona offline, custa zero e não envia nada para fora.

**Camada 1: Gemini pela nuvem via Firebase AI Logic.**

- Chamar a API do Gemini direto do app exige proteger a cota e os prompts; a Firebase recomenda App Check, restrição da chave e monitoramento. [firebase.google.com/docs/ai-logic/security-checklist]
- O App Check passou a ser **obrigatório** para usar o Firebase AI Logic a partir de 2 de novembro de 2026. [mesma fonte]
- Há plugin para Flutter (`firebase_ai`). [firebase.google.com/docs/ai-logic/app-check]
- **Seu APK fora da Play:** a Play Integrity padrão exige o selo `PLAY_RECOGNIZED`, que apps fora da Play não recebem. Para distribuição só fora da Play, a tabela oficial manda **não exigir** `PLAY_RECOGNIZED` nem `LICENSED` e exigir integridade do dispositivo. [firebase.google.com/docs/app-check/android]
- **Privacidade:** na camada gratuita da API Gemini, o campo «usado para melhorar nossos produtos» está como **Sim**; na paga, **Não**. [ai.google.dev/gemini-api/docs/pricing] Logo: no plano gratuito **não envie** anotações pessoais, nem textos que você não postaria publicamente.
- Limites do plano gratuito mudam por modelo; consulte a página de preços no dia de implementar. [ai.google.dev/gemini-api/docs/rate-limits]

**Camada 2: Gemini Nano no aparelho (bônus).**

- ML Kit GenAI Prompt API roda no aparelho, sem internet e sem custo por chamada. [developers.google.com/ml-kit/genai]
- Só funciona em **lista restrita de aparelhos** (Pixel 9/10, Galaxy S25/S26, Xiaomi 15/17 e alguns outros) e **só com o app em primeiro plano**. [mesma fonte]
- A Prompt API foi lançada em alfa em outubro de 2025. [android-developers.googleblog.com, 30/10/2025]
- **[Recomendação]** o Moto G17 não aparece na lista de aparelhos compatíveis que consultei, então esta camada fica fora do seu plano.

**O que a IA faria (todos opcionais):**

1. Transformar «pagar a luz amanhã às 18h» em tarefa com data e hora.
2. Resumir suas anotações de um livro.
3. Sugerir o próximo livro a partir da sua estante.
4. Variar o texto do mascote.
5. Montar o resumo da revisão semanal.

**Regras de segurança da IA [Recomendação]:**

- A IA **propõe**, você **confirma**. Nada é criado ou apagado sozinho.
- Peça saída em JSON e valide antes de usar.
- Trate texto de anotações como não confiável: nunca deixe o texto mudar as instruções do sistema.
- Se a IA falhar ou estiver sem internet, o app volta para a Camada 0 sem erro na tela.

**Prompt de exemplo (tarefa por frase):**

```text
Você converte frases em tarefas. Responda SOMENTE com JSON válido neste formato:
{"titulo": string, "data": "AAAA-MM-DD" ou null, "hora": "HH:MM" ou null, "repete": "nenhuma"|"diaria"|"semanal"|"mensal"}
Fuso: America/Sao_Paulo. Data de hoje: {{hoje}}.
Frase: {{frase_do_usuario}}
```

### 11.2 IA para construir o app

- **[Recomendação]** Use um agente de código (por exemplo Claude Code, que roda no terminal ou no app desktop) e entregue **este documento** como especificação.
- Peça **uma fase por vez** e exija em cada fase: `flutter analyze` sem erros, testes passando e um resumo do que mudou.
- Peça para o agente **citar a documentação oficial** de qualquer API do Android que usar, e confira os trechos de permissões e alarmes manualmente.
- Não cole chaves de API nem o arquivo da keystore no chat.

## 12. Segurança e privacidade

**Regra 1: nenhum segredo dentro do APK.** Quem baixa o APK consegue extrair tudo que está nele. Chaves ficam no Firebase/servidor, não no código. [firebase.google.com/docs/ai-logic/security-checklist]

**Regra 2: proteja a chave do Firebase.**

- Restrinja a chave ao nome do pacote e ao SHA-1 do seu app e deixe na lista só as APIs necessárias (inclusive a do Firebase AI Logic). [mesma fonte]
- Ative a proteção contra repetição de token (replay) do App Check. [firebase.google.com/docs/ai-logic/app-check]
- Ative o monitoramento de IA no console para ver picos de uso. [mesma fonte]

**Regra 3: armazenamento local (OWASP MASVS).**

- Nível L1: guardar dados na pasta interna do app, sem criptografia, é suficiente. Nível L2 pede criptografia com chaves no Android Keystore. [mas.owasp.org, MASTG-TEST-0001]
- A biblioteca Jetpack Security Crypto (EncryptedSharedPreferences) foi **descontinuada**; o pacote flutter_secure_storage migrou para cifras próprias. [mas.owasp.org, MASTG-KNOW-0036; github.com/juliansteenbakker/flutter_secure_storage]
- **[Recomendação]** Seus dados (tarefas, livros) ficam no banco comum do app. Tokens ou chaves, se um dia existirem, ficam no `flutter_secure_storage`. Se quiser banco criptografado, é decisão da Fase 5.
- A OWASP lista como fontes de vazamento: logs, backups do Android, cache do teclado e capturas de tela. [mas.owasp.org] **[Recomendação]** não registre textos de anotações em log e defina conscientemente o backup automático do Android.

**Regra 4: assinatura do app.** A keystore é privada e não vai para repositório público. [docs.flutter.dev/deployment/android] Guarde duas cópias fora do computador. Se perder a chave, não consegue mais atualizar o app por cima.

**Regra 5: permissões mínimas.** Só as da seção 6 (e as da seção 8.2, se você usar o modo foco) e `INTERNET`. Sem acesso a contatos, localização, câmera ou arquivos.

**Regra 6: código de lançamento.** O R8 (encolhe e ofusca o código) já vem ativo no build de release. [docs.flutter.dev/deployment/android]

**Regra 7: dependências.** Antes de adicionar um pacote, veja no pub.dev a data da última atualização e o número de curtidas. O caso do Isar mostra o risco de pacote abandonado. [dev.to/dataformathub]

**LGPD:** a lei **não se aplica** a tratamento de dados feito por pessoa física para fins exclusivamente particulares e não econômicos. [Lei 13.709/2018, art. 4º, I, planalto.gov.br] Se você um dia distribuir para outras pessoas ou cobrar, isso muda: precisará de política de privacidade e tratamento adequado. Não sou advogado; confirme com um profissional se for lançar publicamente.

## 13. Design

- Texto com contraste mínimo de **4,5:1** (texto pequeno) e **3:1** para ícones e elementos sem texto. [developer.android.com/design/ui/mobile/guides/foundations/accessibility]
- Alvos de toque de pelo menos **48 dp**, mesmo que o ícone seja menor. [mesma fonte; support.google.com/accessibility]
- Tamanhos de fonte em `sp`, para respeitar o tamanho escolhido nas configurações do celular. Corpo de texto não menor que 12 sp. [mesma fonte]
- Toda ação por gesto precisa de alternativa por botão. [mesma fonte]
- Ícones com descrição para o leitor de tela TalkBack; imagens decorativas sem descrição. [developer.android.com/guide/topics/ui/accessibility/apps]
- **[Recomendação]** tema claro e escuro; uma cor principal do mascote; tela inicial com 3 blocos: mascote com frase do dia, «hoje» (tarefas) e «lendo agora» (livro e botão de registrar leitura); botão grande de captura rápida; opção «reduzir animações» para quem quiser o mascote parado.

## 14. Passo a passo para começar (copiar e colar)

**Passo 1: instalar o Flutter e o Android Studio.** Siga o guia oficial para o seu sistema em docs.flutter.dev (é o caminho que a própria equipe do Flutter mantém atualizado). Depois confira:

```bash
flutter doctor
```

Tudo precisa estar com visto ou só com avisos de plataformas que você não usa.

**Passo 2: criar o projeto.**

```bash
flutter create --org br.seunome --platforms=android mascote_rotina
cd mascote_rotina
```

**Passo 3: adicionar os pacotes principais.**

```bash
flutter pub add flutter_local_notifications timezone flutter_timezone permission_handler
flutter pub add drift drift_flutter path_provider
flutter pub add rive
flutter pub add --dev drift_dev build_runner
```

O flutter_local_notifications exige ativar o *core library desugaring* no `android/app/build.gradle.kts`. [pub.dev, exemplo de configuração] Siga o README do pacote para essa parte, porque ela muda entre versões.

**Passo 4: rodar no celular de verdade.** Ative a depuração USB no celular, conecte e rode:

```bash
flutter devices
flutter run
```

Emulador não reproduz bem o comportamento de bateria do seu fabricante. Teste lembretes **sempre no aparelho real**.

**Passo 5: criar a chave de assinatura (uma vez só).** Comando oficial para Linux/macOS: [docs.flutter.dev/deployment/android]

```bash
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -storetype JKS -keysize 2048 -validity 10000 -alias upload
```

No Windows (PowerShell), a documentação usa `$env:USERPROFILE\upload-keystore.jks` como destino. Depois crie `android/key.properties` e configure o Gradle como mostra a página oficial. Esse arquivo e a keystore **nunca** vão para o GitHub.

**Passo 6: gerar o APK.**

```bash
flutter build apk --release --split-per-abi
```

Gera um APK por arquitetura de processador; para celulares atuais, use o `arm64-v8a`. [exemplo em github.com/E2517/flutter-mobile-appcenter] Instale com cabo:

```bash
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

**Passo 7: registrar o app na verificação de desenvolvedor do Google (explicação na seção 15).**

## 15. Como instalar o APK: o que mudou em 2026

Isto afeta diretamente o seu plano, porque o Brasil foi um dos primeiros países.

- Desde **30 de setembro de 2026**, em celulares certificados no Brasil, Indonésia, Singapura e Tailândia, lojas participantes só instalam ou atualizam apps de desenvolvedores registrados. Apps não registrados ainda podem ser instalados por ADB ou pelo «fluxo avançado». [android-developers.googleblog.com, junho/2026]
- Pelas fontes secundárias, a **primeira fase** vale só para sete lojas participantes; download direto de APK **não** estava bloqueado. [medianama.com, atualizado em 13/11/2026; primetestlab.com] Confirme em developer.android.com/developer-verification, porque as regras mudam.
- A expansão **global** começa em **janeiro de 2027**, com sete distribuidores (Google Play, Galaxy Store, Honor, Oppo, Xiaomi, Transsion e Vivo). [developer.android.com/blog/posts/android-developer-verification-2027]
- Para estudantes e hobistas existe a **conta de distribuição limitada**: compartilha o app com até **20 aparelhos**, sem documento oficial e sem taxa; basta um e-mail. [developer.android.com, blog de junho/2026]

**[Recomendação]** registre o app (nome do pacote + impressão digital SHA-256 da chave) no Android Developer Console, na conta limitada. É grátis e evita surpresa quando sua instalação passar a ser verificada. O Android Studio também mostra o status de registro ao gerar APK assinado. [blog oficial, março/2026]

## 16. Roadmap em fases

**Fase 0: preparação (1 dia).** Ambiente instalado, projeto criado, app «Olá» rodando no celular real. *Pronto quando:* o APK instala e abre.

**Fase 1: tarefas + lembretes + mascote fixo (1 a 2 semanas).** Banco Drift, lista de tarefas, notificação agendada, tela «Saúde dos lembretes», mascote com 5 imagens. *Pronto quando:* um lembrete com hora toca com o app fechado, depois de reiniciar o celular e com a tela bloqueada, no seu aparelho.

**Fase 2: livros (1 a 2 semanas).** Busca no Open Library com cache e User-Agent, estantes, progresso, meta diária, sequência flexível. *Pronto quando:* você cadastra 20 livros reais e registra 3 dias de leitura.

**Fase 2B: leitor de PDF e modo foco (2 a 3 semanas).** Importar PDF, ler o sumário, marcar capítulos, progresso por capítulo, serviço de bloqueio, tela de bloqueio, lista de exceções e saída de emergência. *Pronto quando:* em 3 dias de uso real, nenhum app fora da lista abre antes de você concluir o capítulo, e ao concluir tudo libera na hora.

**Fase 3: projetos e revisão semanal (1 semana).** Próxima ação, projeto parado, captura rápida, widget. *Pronto quando:* a revisão semanal roda em 5 minutos.

**Fase 4: IA (1 semana).** Firebase AI Logic + App Check, tarefa por frase, fallback para Camada 0. *Pronto quando:* a IA ligada e desligada dá o mesmo app utilizável.

**Fase 5: polimento e release (1 semana).** Mascote em Rive, tema escuro, acessibilidade (TalkBack, fonte grande), revisão de permissões, APK assinado, registro no Developer Console. *Pronto quando:* você usa o app 14 dias seguidos sem desativar as notificações.

*Os prazos são estimativas minhas para uma pessoa em tempo parcial; nenhuma fonte garante esses números.*

## 17. Testes (lista curta)

- Lembrete com app fechado, tela bloqueada, modo economia de bateria ligado.
- Reiniciar o celular e ver se os lembretes continuam.
- Revogar «Alarmes e lembretes» nas configurações e ver se o app avisa. (As próprias instruções do Android sugerem testar assim. [developer.android.com/about/versions/14/changes/schedule-exact-alarms])
- Trocar o fuso horário e o horário de verão.
- Modo avião: tudo funciona, exceto livros novos e IA.
- Fonte do sistema no máximo e TalkBack ligado.
- Acessibilidade: rodar o app **Accessibility Scanner** do Google. [developer.android.com]

## 18. Riscos e pontos abertos

1. **Lembretes em celulares com bateria agressiva:** é o maior risco técnico. Mitigação: tela de saúde dos lembretes e teste no seu aparelho.
2. **Regras de instalação de APK:** mudam em 2027. Mitigação: registrar o app agora.
3. **Gemini grátis usa seus dados para melhorar produtos:** mitigação: Camada 0 por padrão e não enviar anotações pessoais.
4. **Open Library em português:** cobertura não verificada.
5. **Mascote vira chato:** mitigação: limite de mensagens e opção de silenciar.
6. **Preços e limites da API Gemini:** a página oficial mostra valores diferentes por modelo e com datas de mudança; não fixe custo no plano sem conferir no dia.
7. **Seu celular e o que falta saber:** o Moto G17 (Android 15, Helio G81) é um aparelho de entrada, então tudo precisa ser leve e testado nele. Ainda falta saber se você pretende, um dia, publicar para outras pessoas.

## 19. Fontes

**Android e Flutter**

- Alarmes: https://developer.android.com/training/scheduling/alarms
- Alarmes exatos (Android 14): https://developer.android.com/about/versions/14/changes/schedule-exact-alarms
- Acessibilidade: https://developer.android.com/design/ui/mobile/guides/foundations/accessibility e https://developer.android.com/guide/topics/ui/accessibility/apps
- Verificação de desenvolvedores: https://developer.android.com/developer-verification, https://developer.android.com/blog/posts/android-developer-verification-2027, https://android-developers.googleblog.com/2026/06/android-developer-verification.html
- Build e assinatura no Flutter: https://docs.flutter.dev/deployment/android
- Notificações locais (exemplos e problemas): https://dev.to/mxomasuku/build-reliable-local-notifications-in-flutter-step-by-step-3l1f e https://github.com/MaikuB/flutter_local_notifications/issues/2737

**IA e Firebase**

- Checklist de segurança: https://firebase.google.com/docs/ai-logic/security-checklist
- App Check no AI Logic: https://firebase.google.com/docs/ai-logic/app-check
- App Check no Android (Play Integrity): https://firebase.google.com/docs/app-check/android
- Preços e limites da API Gemini: https://ai.google.dev/gemini-api/docs/pricing e https://ai.google.dev/gemini-api/docs/rate-limits
- ML Kit GenAI (Gemini Nano): https://developers.google.com/ml-kit/genai

**Dados, livros e segurança**

- OWASP MASTG (armazenamento): https://mas.owasp.org/MASTG/knowledge/android/MASVS-STORAGE/MASTG-KNOW-0036/ e https://mas.owasp.org/MASTG/tests/android/MASVS-STORAGE/MASTG-TEST-0001
- flutter_secure_storage (histórico de versões): https://github.com/juliansteenbakker/flutter_secure_storage/releases
- Bancos de dados Flutter 2026: https://gtstu.com/?p=5109 e https://dev.to/dataformathub/offline-first-2026-why-most-developers-fail-at-data-synchronization-g4b
- Open Library API: https://openlibrary.org/developers/api
- LGPD: https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/L13709.htm

**Hábito e produtos de referência**

- UCL, formação de hábito: https://www.ucl.ac.uk/news/2009/aug/how-long-does-it-take-form-habit
- Resumo do estudo: https://jamesclear.com/new-habit
- Apps de leitura: TechCrunch (25/10/2026) https://techcrunch.com/2026/10/25/5-best-apps-track-reading-discover-new-books/ e Book Riot https://bookriot.com/new-reading-tracker-apps-to-try

**Mascote**

- Pacote Rive Flutter: https://pub.dev/packages/rive
- LottieFiles vs Rive: https://lottiefiles.com/blog/lottie-animations/lottiefiles-or-rive.md

**Leitura de PDF e bloqueio de apps (adicionado depois)**

- pdfrx (visualizador de PDF para Flutter): https://github.com/espresso3389/pdfrx
- Bloquear apps sem serviço de acessibilidade: https://dev.to/rexa/how-to-block-apps-on-android-without-an-accessibilityservice-5gog
- Início de telas a partir do segundo plano: https://developer.android.com/guide/components/activities/background-starts
- Mudanças do Android 15 (serviços em primeiro plano): https://developer.android.com/about/versions/15/behavior-changes-15
- Tipos de serviço em primeiro plano: https://developer.android.com/develop/background-work/services/fgs/service-types
- Mudanças em serviços em primeiro plano: https://developer.android.com/develop/background-work/services/fgs/changes
- Configurações restritas (Google): https://support.google.com/android/answer/12623953
- UsageStatsManager: https://developer.android.com/reference/android/app/usage/UsageStatsManager
- Plugin usage_stats: https://pub.dev/packages/usage_stats
- Plugin block_app: https://pub.dev/packages/block_app
- Moto G17 (especificações): https://www.notebookcheck.net/Motorola-Moto-G17.1306243.0.html e https://m.gsmarena.com/motorola_moto_g17_moto_g17_power_features_price_sale_date-news-71305.php
