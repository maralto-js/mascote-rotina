# Fase 7 — Capi vivo (opcional, pós-v1.0)

**Objetivo:** transformar o medalhão estático em um mascote que parece vivo — no espírito dos companheiros animados de apps de IA — sem 3D, sem Rive e sem custo.

**Status:** protótipo implementado em 04/12/2026 no APK `0.1.0+5`. O restante (reações e fala) entra depois da Fase 6.

## 1. O que "vivo" significa aqui

| Camada | Comportamento |
|---|---|
| Idle | respiração de 3 s, piscada a cada 4–7 s, orelha tremendo a cada 6–9 s, lenço balançando, peso mudando de lado |
| Olhar | olhos seguem o toque/dedo; cabeça inclina no máximo 4° e volta com mola |
| Reação | tarefa concluída: squash + orelhas em pé + lenço quicando; tarefa criada: inclinação "pensando"; 20 páginas: celebração; inatividade: sono |
| Toque | toque curto: pisca e mexe a orelha; toque longo: "carinho" (olhos fechados, feliz); arrastar: olha na direção |
| Fala | balão de texto curto, no máximo 1 espontâneo por período; TTS offline é opcional e fica para depois |

## 2. Como fazer (Flutter nativo)

- **Rig 2D**, não desenho quadro a quadro: o `CustomPainter` atual já é dividido em partes. Cada parte vira um grupo com `Matrix4`/`Canvas.transform` próprio.
- **Um único `CapiController`** (`ChangeNotifier`) com `mood`, `lookAt`, `pet()`, `celebrate()`; um `AnimationController` mestre + `SpringSimulation` para impactos.
- **Repintura só do mascote:** `RepaintBoundary` + `repaint: controller`; nada de reconstruir a tela.
- **Ciclo de vida:** pausa o ticker quando o app vai para segundo plano ou o mascote sai da tela.
- **Acessibilidade:** com `disableAnimations`, pose estática e troca por cross-fade; `Semantics` anuncia o estado ("Capi está comemorando").
- **Sem dependência nova.** Impacto no APK: < 100 KB.

## 3. O que NÃO fazer

| Alternativa | Por que fica de fora |
|---|---|
| Rive | splash no plano grátis; remover custa US$ 9/mês |
| Lottie | runtime é grátis, mas exige autoria externa (After Effects) e +1 MB |
| 3D (Blender/glTF) | tamanho, bateria e risco no Helio G81; o ganho sobre um rig 2D bem feito é pequeno no tamanho de 48–128 dp |
| Sprite sheet | perde nitidez em qualquer densidade e engorda o APK |
| Live wallpaper / ícone animado | fora do escopo: o Android não anima ícone de notificação e widget animado é frágil |

## 4. Critérios de aceite

- Os 5 estados (`idle`, `happy`, `thinking`, `sleeping`, `celebrating`) visivelmente distintos.
- Piscada e olhar a 60 fps no emulador e no G17, sem jank no perfil.
- `disableAnimations` desliga tudo sem quebrar layout.
- Nenhuma mensagem espontânea duplicada no mesmo período; botão de silenciar em Ajustes.
- APK cresce menos de 100 KB e `flutter analyze`/testes continuam limpos.

## 5. Custo e prazo

- **R$ 0.** Nenhum asset, licença ou API.
- **3 a 5 dias** em tempo parcial: 1 dia de rig, 1–2 de estados, 1 de reações/toque, 1 de polimento e testes.
- Pode ser fatiado: primeiro idle + piscada + olhar (o que mais entrega a sensação de vida), depois reações.


---

## 6. O que já está no protótipo (`0.1.0+5`)

- Respiração contínua de 6 s (escala 1,000–1,012), sem reconstruir a tela.
- Piscada aleatória entre 3,4 s e 6,6 s, com pálpebra desenhada.
- Twitch de orelha entre 6,8 s e 11 s.
- Olhos seguem o dedo por até 1,3 s e voltam ao centro com `easeOutCubic`.
- Cabeça inclina até ~3,4° junto com o olhar; lenço ondula ~2,5°.
- Toque curto também dispara piscada e orelha.
- `disableAnimations` desliga tudo e deixa a pose estática.

**Ainda falta:** estados `happy`, `thinking`, `sleeping`, `celebrating`, carinho por toque longo e balão de fala.
