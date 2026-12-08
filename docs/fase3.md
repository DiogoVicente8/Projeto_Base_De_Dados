# Fase 3 — Exploração, controlo de acesso e testes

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
4. `triggers.sql`, `roles.sql`

Ficheiros usados: `sql/triggers.sql`, `sql/roles.sql`,
`testes/fase3_triggers.sql` e `testes/fase3_roles.sql`.

---

## 3. 7.1 Consultas Q01–Q07 (revisão)

Ficheiro: `sql/consultas.sql` (Q01–Q07).

- **Q01–Q03:** as datas/identificadores nas CTE `parametros` são valores de
  exemplo a substituir ao executar a consulta. Q01 e Q03 excluem reservas
  canceladas; Q02 inclui-as intencionalmente para mostrar o histórico.
- **Q04–Q05:** usam `v_reserva_total`; Q04 inclui canceladas e apresenta o total
  previsto, enquanto Q05 restringe a concluídas com saldo positivo.
- **Q06:** manter `2026-11-14` como data de referência fixa. A consulta é uma
  fotografia reprodutível do ano de 2026, incluindo apenas o período decorrido
  até essa data; `CURRENT_DATE` faria os resultados variar conforme o dia da
  execução e, após 2026, já não representaria esse ano corretamente. Alterar a
  referência exige atualizar também a janela anual `2026-01-01`–`2027-01-01`.
  O script não foi alterado.
- **Q07:** mede estadias concluídas e mantém tipos sem estadias, com contagem
  zero e média `NULL`.
- **`HAVING`:** nenhuma Q01–Q07 ganha com esta cláusula. Q01–Q03 e Q05 filtram
  linhas antes de agregação; Q04 não agrega; Q06 e Q07 apresentam todos os
  grupos, incluindo os de ocupação/contagem zero. Não há requisito para excluir
  grupos agregados.

**Resultado da revisão:** Q01–Q07 mantêm-se. Os filtros de estado são
consistentes com os objetivos descritos; não se acrescenta `HAVING`. A revisão
foi feita por leitura do SQL, sem execução das consultas.

---

## 4. 7.2 Roles e vista do auditor

### 4.1 Papéis (fonte: `docs/fase1.md`, secção 5)

Três roles de grupo, sem `LOGIN` (`NOLOGIN`), às quais se associam utilizadores
de teste. Privilégios mínimos necessários:

| Role | Pode | Não pode |
|---|---|---|
| `rececionista` | `SELECT` em tudo o que precisa; `INSERT`/`UPDATE` em `cliente`, `reserva`, `reserva_quarto`; apenas `INSERT` em `consumo` e `pagamento` | alterar `tipo_quarto` (preços base), `servico`, `funcionario`; `UPDATE`/`DELETE` em `consumo` e `pagamento`; `DELETE` em dados históricos (RD14) |
| `gestor` | `SELECT` em tudo; `INSERT`/`UPDATE` em `quarto`, `tipo_quarto`, `servico`, `funcionario` | sem permissões de escrita em reservas, consumos e pagamentos; `DELETE` de dados históricos (RD14) |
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

| R01 | Rececionista cria reserva e associa quarto | permitido |
| R02 | Rececionista altera preço base de tipo de quarto | negado |
| R03 | Rececionista apaga reservas | negado |
| R04 | Rececionista altera pagamento registado | negado |
| R05 | Gestor atualiza serviço | permitido |
| R06 | Gestor apaga pagamentos | negado |
| R07 | Auditor consulta vista de reservas | permitido |
| R08 | Auditor consulta email em `cliente` | negado |
| R09 | Confirmar que as vistas não expõem email/telefone | sem colunas de contacto |
| R10 | Auditor insere pagamento | negado |

Resultados descritos conforme os casos e as mensagens esperadas em
`testes/fase3_roles.sql`.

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
- As funções dos dois triggers RN03 usam `SECURITY DEFINER`: a verificação e o
  bloqueio correm com as permissões do dono da função, permitindo que a
  rececionista insira reservas sem receber acesso direto às linhas de `quarto`
  necessário ao `FOR UPDATE`. O `search_path` é fixado em `public`.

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
| RN03 | trigger em `reserva_quarto` e `reserva` | feito |
| RN04 | trigger em `reserva_quarto` | feito |
| RN06 | trigger em `reserva_quarto` | feito |
| RN10 | trigger em `reserva_quarto` | feito |
| RN11 (núcleo) | trigger em `reserva` | feito |

---

## 6. 7.4 Testes de integridade

Ficheiro: `testes/fase3_triggers.sql`. Cada teste corre numa transação
terminada em `ROLLBACK`, para não alterar os dados de referência. Os casos
rejeitados usam `DO $$ ... EXCEPTION ... $$` para registar a mensagem.

| Id | Regra | Caso | Esperado |
|---|---|---|---|
| T01 | RN03 | Reserva sobreposta no mesmo quarto | rejeitado — esperado |
| T02 | RN03 | Entrada no dia de saída de outra reserva | aceite — esperado |
| T03 | RN03 | Período sobreposto com reserva **cancelada** | aceite — esperado |
| T04 | RN03 | Alterar datas de uma reserva para sobrepor outra | rejeitado — esperado |
| T05 | RN03 | Reativar reserva cancelada que passaria a sobrepor | rejeitado — esperado |
| T06 | RN04 | Incluir quarto em manutenção (105) numa nova reserva | rejeitado — esperado |
| T07 | RN04 | Incluir quarto operacional | aceite — esperado |
| T08 | RN06 | `n_hospedes` acima de `capacidade_max` | rejeitado — esperado |
| T09 | RN06 | `n_hospedes` igual a `capacidade_max` | aceite — esperado |
| T10 | RN10 | Check-in em reserva `confirmada` | aceite — esperado |
| T11 | RN10 | Check-in em reserva `cancelada` | rejeitado — esperado |
| T12 | RN10 | Check-in do segundo quarto de reserva `em_curso` | aceite — esperado |
| T13 | RN11 | Cancelar reserva que já tem check-in | rejeitado — esperado |
| T14 | RN11 | Cancelar reserva sem check-in | aceite — esperado |

Os resultados acima são os esperados pelo script; não foram confirmados por
execução nesta documentação.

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
