# Fase 3 — Exploração, controlo de acesso e testes

> **Estado deste documento:** rascunho da parte do Diogo. Cada secção descreve a
> regra, o mecanismo escolhido e o plano de teste. As linhas marcadas
> **«Resultado: por preencher»** só devem ser completadas depois de executar os
> scripts em PostgreSQL. As secções do João (7.5 e 7.7) estão no fim, por preencher.

## Índice

1. [Divisão do trabalho](#1-divisão-do-trabalho)
2. [Ordem de execução e dependências](#2-ordem-de-execução-e-dependências)
3. [7.1 Consultas Q01–Q07 (revisão)](#3-71-consultas-q01q07-revisão)
4. [7.2 Roles e vista do auditor](#4-72-roles-e-vista-do-auditor)
5. [7.3 Triggers do núcleo](#5-73-triggers-do-núcleo)
6. [7.4 Testes de integridade](#6-74-testes-de-integridade)
7. [7.6 Concorrência](#7-76-concorrência)
8. [Partes do João](#8-partes-do-joão)

---

## 1. Divisão do trabalho

| Ponto | Diogo | João |
|---|---|---|
| Feedback da v2.0 | Em conjunto | Em conjunto |
| 7.1 Consultas | Revê Q01–Q07 | Revê Q08–Q14 e usa `HAVING` onde for natural |
| 7.2 Roles e vista do auditor | Faz e testa | Revê |
| 7.3 Triggers | RN03, RN04, RN06, RN10/RN11 | RN15, RN11/RN12 nos consumos, RN14, `n_seq` automático |
| 7.4 Testes de integridade | Os dos seus triggers | Os dos seus triggers e os testes da Fase 2 |
| 7.5 Transações | — | Faz |
| 7.6 Concorrência | Faz | Sessão B |
| 7.7 Desempenho e índices | — | Faz |

---

## 2. Ordem de execução e dependências

Os triggers e as roles só são criados **depois** do povoamento. O povoamento
da Fase 2 inclui reservas concluídas com check-in real e o quarto 105 em
manutenção; se os triggers já existissem, a carga rejeitaria dados históricos
legítimos. Ordem prevista no `run_all.sql`:

1. `drop.sql`
2. `Table.sql`, `servicos_pagamentos.sql`, `vistas.sql`
3. `povoamento_nucleo.sql`, `povoamento_servicos.sql`
4. **novo:** `triggers_nucleo.sql`, `triggers_vendas.sql`, `roles.sql`

Ficheiros a criar pelo Diogo: `sql/triggers_nucleo.sql`, `sql/roles.sql`,
`testes/fase3_triggers_nucleo.sql`, `testes/fase3_roles.sql`,
`testes/fase3_concorrencia.md`.

---

## 3. 7.1 Consultas Q01–Q07 (revisão)

Ficheiro: `sql/consultas.sql` (Q01–Q07). Pontos a verificar na revisão:

| Ponto | Verificação |
|---|---|
| Parâmetros | Q01–Q03 usam parâmetros de exemplo nas CTE `parametros`; confirmar que estão documentados. |
| Q06 | Usa a referência fixa `2026-11-14`; decidir se se mantém (reprodutibilidade dos resultados) ou se passa a `CURRENT_DATE`. |
| Estado das reservas | Confirmar que cada consulta trata corretamente as reservas canceladas (RN03, RD14). |
| `HAVING` / agregações | Verificar se alguma consulta com agrupamento beneficia de `HAVING` em vez de filtro posterior. |

Resultado da revisão: **por preencher**.

---

## 4. 7.2 Roles e vista do auditor

### 4.1 Papéis (fonte: `docs/fase1.md`, secção 5)

Três roles de grupo, sem `LOGIN` (`NOLOGIN`), às quais se associam utilizadores
de teste. Privilégios mínimos necessários:

| Role | Pode | Não pode |
|---|---|---|
| `rececionista` | `SELECT` em tudo o que precisa; `INSERT`/`UPDATE` em `cliente`, `reserva`, `reserva_quarto`, `consumo`, `pagamento` | alterar `tipo_quarto` (preços base), `servico`, `funcionario`; `DELETE` em dados históricos (RD14) |
| `gestor` | `SELECT` em tudo; `INSERT`/`UPDATE` em `quarto`, `tipo_quarto`, `servico`, `funcionario` | `DELETE` de reservas, consumos e pagamentos (RD14) |
| `auditor` | `SELECT` **apenas** nas vistas de auditoria | qualquer escrita; ver `email` e `telefone` dos clientes |

Decisão: ninguém tem `DELETE` sobre `reserva`, `reserva_quarto`, `consumo` e
`pagamento`, porque RD14 exige manter o histórico de reservas concluídas e canceladas.

### 4.2 Vista do auditor

O auditor não deve ver contactos pessoais. Proposta: vistas derivadas que
excluem `email` e `telefone`, e **revogar** o acesso às tabelas base:

- `v_auditor_reserva`: `v_reserva_total` com o nome do cliente (sem contactos).
- `v_auditor_consumo` e `v_auditor_pagamento`: valores e datas para conferir receitas.

### 4.3 Testes de roles

Cada role é testada com `SET ROLE`. Casos mínimos:

| Role | Operação | Resultado esperado |
|---|---|---|
| `rececionista` | `INSERT` numa reserva | permitido |
| `rececionista` | `UPDATE tipo_quarto SET preco_base_noite = ...` | `permission denied` |
| `rececionista` | `DELETE FROM reserva` | `permission denied` |
| `gestor` | `UPDATE servico SET preco_unitario = ...` | permitido |
| `gestor` | `DELETE FROM pagamento` | `permission denied` |
| `auditor` | `SELECT` em `v_auditor_reserva` | permitido |
| `auditor` | `SELECT email FROM cliente` | `permission denied` |
| `auditor` | qualquer `INSERT`/`UPDATE`/`DELETE` | `permission denied` |

Resultado: **por preencher**.

---

## 5. 7.3 Triggers do núcleo

Princípio: uma regra que envolve mais de uma tabela não cabe num `CHECK`, e o
trigger tem de cobrir **também** as alterações nas tabelas relacionadas, não só a
tabela filha (limite já identificado na Fase 2).

### 5.1 RN03 — sem sobreposição de reservas no mesmo quarto

> Um quarto não pode estar em duas reservas não canceladas com períodos
> sobrepostos. O dia de saída pode coincidir com o dia de entrada de outra.

- **Teste de sobreposição:** `A.entrada < B.saida AND A.saida > B.entrada`. A
  desigualdade estrita permite saída e entrada no mesmo dia.
- **Reservas canceladas** são ignoradas.
- **Triggers:**
  - `BEFORE INSERT OR UPDATE OF id_reserva, numero_quarto ON reserva_quarto`;
  - `BEFORE UPDATE OF data_entrada_prev, data_saida_prev, estado ON reserva`, para
    que alterar datas ou reativar uma reserva cancelada não contorne a regra.
- **Bloqueio:** antes de verificar, a função bloqueia a linha do quarto
  (`SELECT ... FROM quarto WHERE numero = ... FOR UPDATE`; no trigger de `reserva`,
  todos os quartos da reserva, por ordem crescente de `numero`, para evitar
  deadlocks). Sem este bloqueio, duas sessões simultâneas passariam ambas na
  verificação (ver secção 7).

### 5.2 RN04 — quarto em manutenção

> Um quarto em manutenção não pode ser incluído em novas reservas.

- `BEFORE INSERT OR UPDATE OF numero_quarto ON reserva_quarto`: rejeita se
  `quarto.estado = 'manutencao'`.
- Aplica-se só a novas inclusões; não revalida reservas existentes. Colocar um
  quarto em manutenção com reservas futuras fica fora do âmbito (decisão a registar).

### 5.3 RN06 — hóspedes não excedem a capacidade

> O número de hóspedes é pelo menos 1 e não excede a capacidade máxima do tipo do quarto.

- O mínimo de 1 já é garantido por `CHECK` (`ck_reserva_quarto_hospedes`).
- `BEFORE INSERT OR UPDATE OF n_hospedes, numero_quarto ON reserva_quarto`:
  compara `n_hospedes` com `tipo_quarto.capacidade_max`, via `quarto`.
- **Decisão a confirmar com o João:** alterar `quarto.id_tipo` ou
  `tipo_quarto.capacidade_max` não revalida reservas existentes; só se validam
  inserções e alterações de `reserva_quarto`.

### 5.4 RN10 — check-in só em reserva confirmada

> O check-in real só pode ser registado numa reserva confirmada; o check-out é
> posterior ao check-in (já garantido por `CHECK`).

- `BEFORE INSERT OR UPDATE OF data_checkin_real ON reserva_quarto`: dispara apenas
  quando `data_checkin_real` passa a ter valor ou muda.
- **Decisão:** aceitar `confirmada` **e** `em_curso`. Numa reserva com vários
  quartos, o primeiro check-in torna a reserva `em_curso`; exigir estritamente
  `confirmada` impediria o check-in dos restantes quartos.

### 5.5 RN11 (lado do núcleo) — reserva cancelada sem check-in

> Uma reserva cancelada não pode ter check-in nem consumos.

- Inserir check-in numa reserva cancelada fica coberto pelo RN10 (estado não
  admitido).
- `BEFORE UPDATE OF estado ON reserva`: rejeita passar a `cancelada` se algum
  quarto da reserva já tem `data_checkin_real`.
- A parte dos **consumos** (RN11/RN12) é do João.

### 5.6 Cobertura

| Regra | Mecanismo na Fase 3 | Estado |
|---|---|---|
| RN03 | trigger em `reserva_quarto` e `reserva` | por implementar/testar |
| RN04 | trigger em `reserva_quarto` | por implementar/testar |
| RN06 | trigger em `reserva_quarto` | por implementar/testar |
| RN10 | trigger em `reserva_quarto` | por implementar/testar |
| RN11 (núcleo) | trigger em `reserva` | por implementar/testar |

---

## 6. 7.4 Testes de integridade

Ficheiro: `testes/fase3_triggers_nucleo.sql`. Cada teste corre numa transação
terminada em `ROLLBACK`, para não alterar os dados de referência. Os casos
rejeitados usam `DO $$ ... EXCEPTION ... $$` para registar a mensagem.

| Id | Regra | Caso | Esperado |
|---|---|---|---|
| T01 | RN03 | Reserva sobreposta no mesmo quarto | rejeitado |
| T02 | RN03 | Entrada no dia de saída de outra reserva | aceite |
| T03 | RN03 | Período sobreposto com reserva **cancelada** | aceite |
| T04 | RN03 | Alterar datas de uma reserva para sobrepor outra | rejeitado |
| T05 | RN03 | Reativar reserva cancelada que passaria a sobrepor | rejeitado |
| T06 | RN04 | Incluir quarto em manutenção (105) numa nova reserva | rejeitado |
| T07 | RN04 | Incluir quarto operacional | aceite |
| T08 | RN06 | `n_hospedes` acima de `capacidade_max` | rejeitado |
| T09 | RN06 | `n_hospedes` igual a `capacidade_max` | aceite |
| T10 | RN10 | Check-in em reserva `confirmada` | aceite |
| T11 | RN10 | Check-in em reserva `cancelada` | rejeitado |
| T12 | RN10 | Check-in do segundo quarto de reserva `em_curso` | aceite |
| T13 | RN11 | Cancelar reserva que já tem check-in | rejeitado |
| T14 | RN11 | Cancelar reserva sem check-in | aceite |

Resultado de cada teste: **por preencher**.

---

## 7. 7.6 Concorrência

### 7.1 Problema

Em `READ COMMITTED` (nível por omissão), duas sessões que reservam o **mesmo
quarto em datas sobrepostas** no mesmo instante não veem as inserções não
confirmadas uma da outra. Um trigger que só faz `SELECT` para detetar a
sobreposição deixa ambas passar, violando RN03.

### 7.2 Cenário (duas sessões `psql`)

| Passo | Sessão A (Diogo) | Sessão B (João) |
|---|---|---|
| 1 | `BEGIN;` | `BEGIN;` |
| 2 | `INSERT` da reserva X no quarto Q, datas D1–D2 | |
| 3 | | `INSERT` da reserva Y no mesmo quarto Q, datas sobrepostas |
| 4 | `COMMIT;` | `COMMIT;` |

### 7.3 Resultado esperado

- **Sem bloqueio:** ambos os `INSERT` e ambos os `COMMIT` são aceites; o quarto
  fica com duas reservas sobrepostas (RN03 violada).
- **Com `SELECT ... FOR UPDATE` no quarto (secção 5.1):** no passo 3 a sessão B
  **espera** pela sessão A; depois do `COMMIT` de A, a verificação de B vê a
  reserva X e rejeita Y.

Também se testa o caso sem sobreposição (quartos diferentes), que não deve
bloquear. Resultado de cada execução, com e sem bloqueio: **por preencher**.

---

## 8. Partes do João

### 7.5 Transações

**Por preencher (João).**

### 7.7 Desempenho e índices

**Por preencher (João).**

### Triggers de vendas e respetivos testes

RN15, RN11/RN12 nos consumos, RN14 e `n_seq` automático: **por preencher (João).**