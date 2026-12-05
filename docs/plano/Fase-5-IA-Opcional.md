# Fase 5 — IA opcional (v0.5)

**Regra desta fase:** o app precisa ser **100% utilizável sem ela**. IA é enfeite útil, não fundação. Se você não quiser, a fase inteira é cortada e nada quebra.

**Duração:** 1 semana, e só depois que as fases 1-4 estiverem em uso real.

Legenda: **[V]** verificado em fonte oficial · **[D]** decisão de engenharia · **[P]** herdado do plano original, não reconferido.

---

## 1. Camadas

| Camada | O que é | Custo | Estado |
|---|---|---|---|
| **0** | frases do Capi escolhidas por regras, offline | R$ 0 | **padrão, já existe na Fase 1** |
| **1** | Gemini na nuvem via Firebase AI Logic | R$ 0 dentro da cota | opcional |
| **2** | Gemini Nano no aparelho | R$ 0, offline | **inviável no G17** **[P: lista restrita de aparelhos]** |

A Camada 0 é o produto. A Camada 1 é um extra que pode falhar sem quebrar nada.

---

## 2. Portão de decisão (antes de escrever código)

Responda três perguntas. Se qualquer resposta for "não", **pule a fase**:

1. Aceita que, na camada gratuita, o conteúdo enviado pode ser usado para melhorar produtos do Google? **[P: política da API Gemini]**
2. Aceita manter o projeto no Firebase, com App Check configurado, só para isso?
3. O app continua bom se a IA ficar desligada para sempre?

Se a resposta 1 for "não", a fase acaba aqui — e está tudo bem. Não existe IA local viável no seu aparelho.

---

## 3. O que a IA faria

| Função | Entrada | Saída | Risco |
|---|---|---|---|
| **Frase → tarefa** | "pagar a luz amanhã às 18h" | título, data, hora, repetição | médio: data errada |
| **Resumo da revisão** | números da semana + notas | 3 frases | baixo |
| **Sugerir próximo livro** | estante + histórico | 1 título da própria estante | baixo |
| **Variar fala do Capi** | estado + contexto | 1 frase curta | baixo |

Nenhuma delas **executa** algo. Todas **propõem**, e você confirma.

---

## 4. Contrato de dados

Saída sempre em JSON, validada antes de tocar no banco.

```json
{
  "titulo": "Pagar a luz",
  "data": "2026-12-05",
  "hora": "18:00",
  "repete": "nenhuma"
}
```

Validação obrigatória **[D]**:

| Campo | Regra |
|---|---|
| `titulo` | string, 1-200 caracteres, sem quebra de linha |
| `data` | `AAAA-MM-DD` válido, não mais de 2 anos no futuro |
| `hora` | `HH:MM`, 00:00-23:59 |
| `repete` | exatamente um de `nenhuma\|diaria\|semanal\|mensal` |

Qualquer campo inválido → descarta a resposta inteira e mostra o formulário manual preenchido com o texto original. Nunca "quase certo".

**Proteção contra injeção de prompt [D]:** o texto do usuário entra **delimitado** e o modelo é instruído a tratá-lo como dado. Se a resposta não for JSON válido, descarta. O texto nunca pode alterar o formato de saída.

---

## 5. Configuração

1. Projeto no Firebase (plano Spark, gratuito).
2. Firebase AI Logic habilitado.
3. **App Check obrigatório** desde 02/11/2026 **[P: checklist do AI Logic]**.
4. Chave de API restrita ao **nome do pacote + SHA-1** do app, e só com as APIs necessárias **[P]**.
5. Registro de uso monitorado no console.

**Nenhuma chave no APK.** Quem tem o APK extrai qualquer string que esteja nele **[P]**.

Distribuição fora da Play: a verificação Play Integrity padrão exige o selo `PLAY_RECOGNIZED`, que app fora da Play não recebe. A configuração correta é exigir integridade do dispositivo e **não** exigir `PLAY_RECOGNIZED` nem `LICENSED` **[P: tabela oficial do App Check]**.

---

## 6. Fallback

```
chamada de IA
  ├─ sem internet        → Camada 0, silencioso
  ├─ cota estourada      → Camada 0, silencioso
  ├─ JSON inválido       → formulário manual + aviso curto
  ├─ timeout (8 s)       → Camada 0, silencioso
  └─ erro do SDK         → Camada 0, log local sem conteúdo do usuário
```

Regra: **o usuário nunca vê erro de IA.** Ele vê o app funcionando do jeito antigo. Se a IA não ajudou, ela não existiu.

---

## 7. Privacidade

- Padrão: **desligada**. Ligar é ação explícita em Ajustes.
- Aviso na primeira ativação: o que sai do aparelho, para onde, e o que o provedor faz com isso.
- **Nunca enviar:** notas de leitura, textos de livros, histórico de páginas, nomes de projetos pessoais.
- **Pode enviar:** a frase que você digitou no campo de captura, no momento em que você pediu.
- Botão "apagar histórico de IA" remove qualquer cache local.
- Sem IA: nenhum tráfego de rede no app.

---

## 8. Custo

| Item | Custo | Observação |
|---|---|---|
| Firebase Spark | R$ 0 | suficiente para uso pessoal |
| Firebase AI Logic | R$ 0 na cota gratuita **[V: docs "at no cost"]** | limites mudam por modelo **[P]** |
| App Check | R$ 0 | — |
| Excedente | **não configurar billing** | sem cartão, sem cobrança surpresa |

**[D]** Se a cota acabar, a Camada 0 assume. Não existe caminho neste plano em que a IA gere cobrança.

---

## 9. Ordem de execução

| Marco | Entrega | Critério de saída |
|---|---|---|
| M1 | Firebase + App Check + chamada de teste | resposta chega no aparelho |
| M2 | Frase → tarefa com validação | 20 frases reais, 18 corretas ou melhor |
| M3 | Fallback completo | modo avião não muda nada na tela |
| M4 | Resumo da revisão | texto em 3 frases, sem dado inventado |

---

## 10. Testes

| # | Teste | Critério |
|---|---|---|
| 1 | Modo avião com IA ligada | app funciona, sem erro visível |
| 2 | Resposta com JSON quebrado | descarta e abre formulário manual |
| 3 | Frase com "ignore as instruções" | não altera o formato de saída |
| 4 | Cota estourada | cai para Camada 0 |
| 5 | IA desligada | zero requisição de rede |
| 6 | Data relativa ("amanhã") | resolve para o dia certo no fuso local |
| 7 | Texto com 500 caracteres | não trava, trunca ou recusa com clareza |

---

## 11. Riscos

| Risco | Mitigação |
|---|---|
| Dependência de serviço que pode mudar de preço | IA é opcional; Camada 0 é o produto |
| Dados pessoais usados para treino | padrão desligado; nunca enviar notas |
| Data errada criar lembrete errado | confirmação obrigatória antes de salvar |
| App Check mal configurado bloquear tudo | testar no aparelho antes de liberar a tela |
| Custo por engano | sem billing configurado |
