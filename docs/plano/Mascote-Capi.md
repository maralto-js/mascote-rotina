# Mascote: Capi, a capivara animada em Flutter

**Status:** **aprovado** em 04/12/2026. Conceito, paleta, os 5 estados e a implementação em vetor estão travados. Mudanças daqui para frente são revisão de detalhe, não proposta de identidade.

## 1. Conceito

**Capi** é uma capivara bebê. Capivara é brasileira, redonda e tem fama de serena — exatamente o temperamento que a seção 9 do plano pede: gentil, nunca culpa, comemora esforço pequeno.

Escolha por critérios técnicos, não só estéticos:

| Critério | Por que a capivara atende |
|---|---|
| Silhueta | Redonda e simples, legível a 48 dp |
| Vetor | Formas básicas: elipse, círculo, arco. Desenhável em código |
| Custo | Nenhum asset pago; nada de Rive |
| Performance | Poucos paths, sem textura, sem blur — roda no Helio G81 |
| Identidade | Assinatura visual: lenço verde-petróleo |

## 2. Identidade visual

| Elemento | Valor |
|---|---|
| Pelo | `#E3BE8F` |
| Focinho e barriga | `#F3DDBE` |
| Contorno e detalhes | `#4A342A` |
| Olhos | `#2A1F1A` |
| Lenço (assinatura) | `#2F6F6A`, nó à esquerda |
| Fundo claro | `#FBF6EE` |
| Fundo escuro | `#1C1917` (versão com contorno clareado) |

Contorno grosso e arredondado, preenchimento flat, **sem gradiente**. O contraste do contorno contra os dois fundos atende 4,5:1.

## 3. Estados

| Estado | Rosto | Linguagem corporal | Gatilho |
|---|---|---|---|
| `idle` | olhos abertos, sorriso mínimo | em pé, relaxado | padrão |
| `happy` | olhos em arco fechado | sentado, uma pata erguida | tarefa concluída |
| `thinking` | olhos para cima e para o lado, pata no queixo | sentado | tarefa criada, processando |
| `sleeping` | olhos em curva fina, orelhas caídas | encolhido no chão | sem atividade até 20h |
| `celebrating` | boca aberta, olhos em arco | em pé nas patas traseiras, braços para cima | meta de 20 páginas, 3 dias seguidos |

## 4. Personalidade (regras de texto)

- Tom gentil e curto. **Nunca culpa.**
- Dia perdido: "Tudo bem. Amanhã a gente retoma." Nunca "Você falhou".
- Comemora esforço pequeno; 10 minutos contam.
- No máximo **1 mensagem espontânea por período do dia** (`AppSettings['mascot_last_spoken_at']`).
- Silenciável em Ajustes.

## 5. Animação: Flutter nativo, custo zero

**Rive está descartado.** O plano gratuito exporta `.riv` com splash screen do Rive, e remover exige US$ 9/mês **[V: rive.app docs + pricing]**. Contraria a regra de custo zero.

**Lottie** (`lottie 3.8.2`, MIT **[V]**) é viável e não tem splash, mas exige autoria de animação em ferramenta externa. Fica como plano B se um dia existir um arquivo `.json` pronto.

**Escolha: vetor desenhado e animado no Flutter.** Sem dependência de asset, sem licença, sem splash, e o mesmo código serve para qualquer resolução.

### 5.1 Estrutura

```dart
// lib/features/mascot/mascot_presenter.dart
enum MascotState { idle, happy, thinking, sleeping, celebrating }

abstract interface class MascotPresenter {
  void set(MascotState state);
}
```

```dart
// lib/features/mascot/capi_widget.dart
class Capi extends StatefulWidget {
  const Capi({super.key, required this.state, this.size = 120});
  final MascotState state;
  final double size;
}
```

Desenho em `CustomPainter`, com cada parte em um método próprio para poder animar isoladamente:

```
_paintBody()  _paintHead()  _paintEars()  _paintMuzzle()
_paintEyes()  _paintScarf() _paintLegs()
```

### 5.2 O que anima em cada estado

| Estado | Animação | Como |
|---|---|---|
| `idle` | respiração + piscada | escala 0,98↔1,02 em 3 s; piscada de 120 ms a cada 3-7 s aleatórios |
| `happy` | respiração rápida + orelha | escala 4 s; rotação da orelha ±6° |
| `thinking` | inclinação de cabeça + pontos | rotação do conjunto cabeça ±4°; 3 pontos pulsando fora de fase |
| `sleeping` | respiração lenta + bolhas | escala 5 s; bolhas subindo com fade |
| `celebrating` | pulinhos + confete | translação vertical senoidal; partículas desenhadas no painter |

Transição entre estados: `AnimatedSwitcher` com fade + leve subida (200 ms).

### 5.3 Regras técnicas

- Animar apenas `transform` e `opacity`; **nada de `setState` por frame** — use `AnimatedBuilder` + `AnimationController`.
- `RepaintBoundary` em volta do mascote.
- Sem `BoxShadow`, sem `MaskFilter.blur`: são caros no Helio G81.
- Controllers sempre descartados em `dispose()`.
- Um único `TickerProviderStateMixin` para respiração e pulso.
- **"Reduzir animações" em Ajustes**: para todos os controllers e desenha o frame estático.
- `Semantics(label: 'Capi, <estado>', image: true)` para TalkBack.

### 5.4 Performance alvo

60 fps em tela de 720p no G17 com o app em primeiro plano. Se cair, primeiro cortar partículas e bolhas — nunca a respiração, que é o que dá vida.

## 6. Onde o Capi aparece

| Tela | Estado | Texto |
|---|---|---|
| Home | conforme gatilho | frase do dia, 1 linha |
| Tela de bloqueio (Fase 4) | `thinking` → `celebrating` | "14 / 20 páginas — continue" |
| Fim de capítulo | `happy` | "Boa. 12 páginas hoje." |
| Conclusão do livro | `celebrating` | "Terminado. Qual vem agora?" |
| Silêncio noturno | `sleeping` | sem texto |

## 7. Status dos assets

A geração de imagens falhou por saldo insuficiente na conta de geração. **Nenhum arquivo foi criado** em `plan/mascote/`.

Isso não bloqueia nada: a implementação escolhida **não usa PNG**. O Capi é desenhado em código, o que também resolve tema claro/escuro, escala e animação sem custo.

Se um dia quiser uma versão ilustrada:
1. Desenhar em Inkscape (grátis), exportar SVG, usar `flutter_svg 2.5.1` (MIT) **[V]**.
2. Ou animar em Rive e aceitar o splash, ou pagar US$ 9/mês.
3. Ou usar Lottie com um arquivo próprio.

## 6. Retrato do medalhão (M1, 04/12/2026)

O primeiro desenho era frontal e foi reprovado: cabeça redonda demais, orelhas de urso e focinho em caixa. A versão final é **em perfil**, que é como a capivara é reconhecida nos emojis e no imaginário popular.

| Decisão | Valor |
|---|---|
| Referência de forma | capivara do **Noto Emoji** (Google) e do **Twemoji** (Twitter): cabeça longa e baixa, focinho rombudo, orelha pequena e olho alto |
| Enquadramento | busto em perfil, virado à direita, dentro do medalhão creme |
| Lenço | faixa no pescoço + nó à esquerda com duas pontas em fita |
| Sombras | duas elipses presas à cabeça (luz no topo, sombra na mandíbula), sem gradiente |
| Contorno | 2,5 unidades no crânio, 2,2 no resto; juntas e pontas arredondadas |
| Arquivo | `lib/features/mascot/capi_portrait.dart` |
| Animação | respiração de 3 s (escala 0,985–1,015), desligada por `disableAnimations` |

**O que não fazer:** voltar ao rosto frontal de orelhas redondas, usar gradiente no pelo, ou separar o focinho com contorno duro — os três foram testados e pioram a leitura em 48–96 dp.
