# Fase 3 — Exploração, controlo de acesso e testes

## Índice

1. [Divisão do trabalho](#1-divisão-do-trabalho)
2. [Ordem de execução e dependências](#2-ordem-de-execução-e-dependências)
3. [7.1 Consultas (revisão)](#3-71-consultas-revisão)
4. [7.2 Roles e vista do auditor](#4-72-roles-e-vista-do-auditor)
5. [7.3 Triggers](#5-73-triggers)
6. [7.4 Testes de integridade](#6-74-testes-de-integridade)
7. [7.5 Transações](#7-75-transações)
8. [7.6 Concorrência](#8-76-concorrência)
9. [7.7 Desempenho e índices](#9-77-desempenho-e-índices)

---

## 1. Divisão do trabalho

| Ponto | Diogo | João |
|---|---|---|
| Feedback da v2.0 | Em conjunto: sem correções (feedback positivo) | Em conjunto: sem correções (feedback positivo) |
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
legítimos. Ordem no `run_all.sql`:

1. `drop.sql`
2. `Table.sql`, `servicos_pagamentos.sql`, `vistas.sql`
3. `povoamento_nucleo.sql`, `povoamento_servicos.sql`
4. `triggers.sql`, `triggers_vendas.sql`, `roles.sql`

Ficheiros usados: `sql/triggers.sql`, `sql/triggers_vendas.sql`,
`sql/roles.sql`, `testes/fase3_triggers.sql`,
`testes/fase3_triggers_vendas.sql`, `testes/fase3_restricoes_vendas.sql`,
`testes/fase3_roles.sql`, `testes/fase3_concorrencia.sql` e
`testes/fase3_desempenho.sql`.
---

## 3. 7.1 Consultas (revisão)

### 3.1 Q01–Q07 (revisão)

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

### 3.2 Q08–Q14 (revisão)

Ficheiro: `sql/consultas.sql` (Q08–Q14). As interpretações de cada pergunta
estão em `docs/fase2.md` (parte do João, secção 6). Ao contrário da revisão
das Q01–Q07, as Q08–Q14 foram **executadas** sobre a base de dados criada
pelo `run_all.sql` (PostgreSQL 18.6, 23/12/2026).

| Id | Resultado observado | Coerente com os dados |
|---|---|---|
| Q08 | 7 serviços; pequeno-almoço em 1.º (14 unidades, 116,00 €); aluguer de bicicleta com 0 (graças ao `LEFT JOIN`) | sim |
| Q09 | 6 clientes; 1.º Bruno Costa (915,00 €); só reservas em curso ou concluídas | sim |
| Q10 | Carla Martins, Eva Sousa, Fátima Rocha e Inês Lopes (esta sem reservas) | sim |
| Q11 | 9 quartos, incluindo o 105 (em manutenção); depende de `CURRENT_DATE` | sim |
| Q12 | 7 meses, de 2025-10 a 2026-11, uma coluna por método de pagamento | sim |
| Q13 | 7 meses de criação; 2026-05 com 33,3 % e 2026-11 com 50,0 % | sim |
| Q14 | 4 funcionários; Marta Almeida em 1.º (5 reservas); Tiago Melo com 0 | sim |

- **Q10 reescrita com `HAVING`.** "Clientes que nunca consumiram" é o mesmo
  que "clientes cujo número de consumos é 0": juntam-se clientes, reservas e
  consumos com `LEFT JOIN` (para manter quem tem 0), agrupa-se por cliente e
  filtra-se com `HAVING COUNT(c.n_seq) = 0`. O filtro é sobre a contagem do
  grupo, por isso tem de ser `HAVING` e não `WHERE`. A versão anterior, com
  `NOT EXISTS`, dava exatamente o mesmo resultado; o `NOT EXISTS` continua a
  ser usado na Q11.
- **Restantes consultas:** não ganham com `HAVING`. Q08, Q12, Q13 e Q14
  mostram todos os grupos, incluindo os de valor zero; Q09 já filtra as
  linhas (estado da reserva) antes de agrupar; Q11 não agrega.

**Resultado da revisão:** Q08–Q14 mantêm-se, com a Q10 reescrita com
`GROUP BY … HAVING`. Com esta alteração, as consultas do projeto usam
`HAVING` e `NOT EXISTS` onde cada um é natural.

---

## 4. 7.2 Roles e vista do auditor

### 4.1 Papéis (fonte: `docs/fase1.md`, secção 5)

Três roles de grupo, sem `LOGIN` (`NOLOGIN`): servem só para agrupar
privilégios e são testadas com `SET ROLE`, sem palavras-passe no repositório.
Privilégios mínimos necessários:

| Role | Pode | Não pode |
|---|---|---|
| `rececionista` | `SELECT` em tudo o que precisa; `INSERT`/`UPDATE` em `cliente`, `reserva`, `reserva_quarto`; apenas `INSERT` em `consumo` e `pagamento` | alterar `tipo_quarto` (preços base), `servico`, `funcionario`; `UPDATE`/`DELETE` em `consumo` e `pagamento`; `DELETE` em dados históricos (RD14) |
| `gestor` | `SELECT` em tudo; `INSERT`/`UPDATE` em `quarto`, `tipo_quarto`, `servico`, `funcionario` | escrever em reservas, consumos e pagamentos; `DELETE` de dados históricos (RD14) |
| `auditor` | `SELECT` **apenas** nas vistas de auditoria | qualquer escrita; ver `email` e `telefone` dos clientes |

Decisão: ninguém tem `DELETE` sobre `reserva`, `reserva_quarto`, `consumo` e
`pagamento`, porque RD14 exige manter o histórico de reservas concluídas e canceladas.

### 4.2 Vistas do auditor

O auditor não vê contactos pessoais. Tem acesso apenas a vistas derivadas que
excluem `email` e `telefone`, e **nenhum** acesso às tabelas base:

- `v_auditor_reserva`: `v_reserva_total` com o nome do cliente (sem contactos).
- `v_auditor_consumo` e `v_auditor_pagamento`: valores e datas para conferir receitas.

### 4.3 Testes de roles

Ficheiro: `testes/fase3_roles.sql`. Cada role é testada com `SET LOCAL ROLE`,
numa transação terminada em `ROLLBACK`.

| Id | Role | Operação | Esperado |
|---|---|---|---|
| R01 | `rececionista` | Cria reserva e associa quarto | permitido |
| R02 | `rececionista` | Altera preço base de tipo de quarto | negado |
| R03 | `rececionista` | Apaga reservas | negado |
| R04 | `rececionista` | Altera pagamento registado | negado |
| R05 | `gestor` | Atualiza serviço | permitido |
| R06 | `gestor` | Apaga pagamentos | negado |
| R07 | `auditor` | Consulta `v_auditor_reserva` | permitido |
| R08 | `auditor` | Consulta `email` em `cliente` | negado |
| R09 | — | Vistas do auditor não expõem `email`/`telefone` | sem colunas de contacto |
| R10 | `auditor` | Insere pagamento | negado |

**Resultado:** R01–R10 comportam-se como esperado (10 de 10). O R01 só passa
porque as funções do RN03 usam `SECURITY DEFINER` (secção 5.1): sem isso, a
rececionista não conseguiria criar reservas.
---

## 5. 7.3 Triggers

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
  verificação (ver secção 8).
- As funções dos dois triggers RN03 usam `SECURITY DEFINER`: a verificação e o
  bloqueio correm com as permissões do dono da função. O `FOR UPDATE` exige
  permissão de `UPDATE` em `quarto`, que a rececionista não deve ter. O
  `search_path` é fixado em `public`.

### 5.2 RN04 — quarto em manutenção

> Um quarto em manutenção não pode ser incluído em novas reservas.

- `BEFORE INSERT OR UPDATE OF numero_quarto ON reserva_quarto`: rejeita se
  `quarto.estado = 'manutencao'`.
- Aplica-se só a novas inclusões; não revalida reservas existentes. Colocar um
  quarto em manutenção com reservas futuras fica fora do âmbito (limitação conhecida).

### 5.3 RN06 — hóspedes não excedem a capacidade

> O número de hóspedes é pelo menos 1 e não excede a capacidade máxima do tipo do quarto.

- O mínimo de 1 já é garantido por `CHECK` (`ck_reserva_quarto_hospedes`).
- `BEFORE INSERT OR UPDATE OF n_hospedes, numero_quarto ON reserva_quarto`:
  compara `n_hospedes` com `tipo_quarto.capacidade_max`, via `quarto`.
- **Limitação conhecida:** alterar `quarto.id_tipo` ou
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

### 5.6 Triggers das vendas

Ficheiro: `sql/triggers_vendas.sql`. Tal como os do núcleo, os triggers são
criados **depois** do povoamento: o `run_all.sql` inclui
`triggers_vendas.sql` logo a seguir a `triggers.sql`, antes de `roles.sql`.
O `run_all.sql` passou também a começar com `\encoding UTF8`, para que as
mensagens dos triggers fiquem com os acentos corretos quando o script é
corrido em Windows.

#### 5.6.1 Consumos — `trg_consumo_validar`

`BEFORE INSERT ON consumo`, função `fn_consumo_validar`:

| Regra | O que faz |
|---|---|
| RN11/RN12 | Rejeita o consumo se a reserva não estiver `em_curso` (cobre canceladas, confirmadas e concluídas) |
| RN12 | Rejeita o consumo se o serviço estiver inativo (`servico.ativo = FALSE`) |
| RN13 | Sem preço indicado, copia o preço atual do serviço para `consumo.preco_unitario` |
| `n_seq` automático | Sem número indicado, usa `MAX(n_seq) + 1` dentro da reserva |

- **Bloqueio:** a função lê a reserva com `FOR UPDATE`. Dois consumos da
  mesma reserva registados ao mesmo tempo ficam em fila e não recebem o
  mesmo `n_seq`.
- **`n_seq` antes do serviço:** o `n_seq` é calculado antes de verificar o
  serviço. Se o serviço não existir, a função devolve a linha sem erro próprio
  e quem rejeita é a FK (`fk_consumo_servico`). Na primeira versão o `n_seq`
  vinha depois, e o teste C06 mostrou que o erro devolvido era "`n_seq` nulo"
  em vez da FK; a ordem foi corrigida.
- Reserva ou serviço inexistentes não dão erro no trigger: ficam para as FK.

#### 5.6.2 Pagamentos — `trg_pagamento_validar`

`BEFORE INSERT OR UPDATE ON pagamento`, função `fn_pagamento_validar`:

| Regra | O que faz |
|---|---|
| RN14 | Rejeita pagamentos com `data_hora` posterior a `LOCALTIMESTAMP` |
| RN15 | Rejeita se o total pago (pagamentos já registados + este) ultrapassar o `total` de `v_reserva_total` |

- **RN14 em trigger e não em `CHECK`:** a condição depende da hora atual, que
  muda; o PostgreSQL desaconselha `CHECK` com funções não imutáveis.
- **RN15 em trigger:** a regra soma linhas de várias tabelas (quartos,
  consumos e pagamentos), o que um `CHECK` não consegue.
- **`UPDATE`:** a soma exclui a própria linha (`id_pagamento <> NEW.id_pagamento`),
  para não contar o valor antigo.
- **Bloqueio:** a reserva é lida com `FOR UPDATE`. Dois pagamentos simultâneos
  da mesma reserva não passam ambos a verificação com o mesmo saldo (o mesmo
  problema da secção 8, aplicado aos pagamentos).

As duas funções usam `SECURITY DEFINER` com `search_path = public`, como as
do RN03 (secção 5.1): o `FOR UPDATE` exige permissões que a rececionista não deve ter.

#### 5.6.3 Limitações conhecidas

- O RN15 só é verificado quando se insere ou altera um pagamento. Reduzir o
  total de uma reserva já paga (por exemplo, apagar um consumo ou baixar um
  `preco_noite`) não é revalidado.
- O trigger dos consumos só cobre `INSERT`. A rececionista não tem `UPDATE`
  em `consumo` (secção 4.1), por isso alterações a consumos ficam reservadas
  ao dono da base de dados.

### 5.7 Cobertura

| Regra | Mecanismo na Fase 3 | Estado |
|---|---|---|
| RN03 | trigger em `reserva_quarto` e `reserva` | feito |
| RN04 | trigger em `reserva_quarto` | feito |
| RN06 | trigger em `reserva_quarto` | feito |
| RN10 | trigger em `reserva_quarto` | feito |
| RN11 (núcleo) | trigger em `reserva` | feito |
| RN11/RN12 (consumos) | trigger em `consumo` | feito |
| RN13 | trigger em `consumo` (preço por omissão) | feito |
| RN14 | trigger em `pagamento` | feito |
| RN15 | trigger em `pagamento` | feito |
| `n_seq` automático | trigger em `consumo` | feito |

---

## 6. 7.4 Testes de integridade

### 6.1 Triggers do núcleo

Ficheiro: `testes/fase3_triggers.sql`. Cada teste corre numa transação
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

**Resultado:** T01–T14 comportam-se como esperado (14 de 14). Cada caso
rejeitado devolve a mensagem da regra correspondente (`RN03`, `RN04`, `RN06`,
`RN10` ou `RN11`).

Os testes das vendas estão em dois ficheiros, no mesmo formato dos do
núcleo: tudo corre numa transação terminada em `ROLLBACK` e cada teste
escreve `OK` ou `FALHOU`.

### 6.2 Triggers das vendas — `testes/fase3_triggers_vendas.sql`

| Id | Regra | Caso | Esperado |
|---|---|---|---|
| V01 | RN13, `n_seq` | Consumo sem preço nem `n_seq` na reserva 4 | aceite, preço 8,50 e `n_seq` seguinte |
| V02 | RN12 | Consumo em reserva `concluida` | rejeitado |
| V03 | RN11 | Consumo em reserva `cancelada` | rejeitado |
| V04 | RN12 | Consumo em reserva só `confirmada` | rejeitado |
| V05 | RN12 | Consumo de serviço inativo | rejeitado |
| V06 | RN13 | Mudar o preço de um serviço | consumos antigos mantêm o preço |
| V07 | RN14 | Pagamento com data no futuro | rejeitado |
| V08 | RN15 | Pagamento 1 cêntimo acima do saldo | rejeitado |
| V09 | RN15 | Pagamento igual ao saldo (caso limite) | aceite, saldo 0 |
| V10 | RN15 | Alterar um pagamento para valor acima do total | rejeitado |

V08 e V09 calculam o saldo a partir da vista em vez de usarem um valor fixo,
para não dependerem do consumo acrescentado no V01.

**Resultado:** V01–V10 comportam-se como esperado (10 de 10).

### 6.3 Restrições declarativas das vendas — `testes/fase3_restricoes_vendas.sql`

Revisão dos testes da Fase 2, agora com os triggers ativos.

| Id | Mecanismo | Caso | Esperado |
|---|---|---|---|
| C01 | — | Consumo válido com `n_seq` e preço indicados | aceite |
| C02 | PK | `n_seq` repetido na mesma reserva | rejeitado (`pk_consumo`) |
| C03 | PK | Mesmo `n_seq` noutra reserva | aceite (chave parcial) |
| C04 | CHECK | Quantidade 0 | rejeitado (`ck_consumo_quantidade`) |
| C05 | FK | Consumo de reserva inexistente | rejeitado (`fk_consumo_reserva`) |
| C06 | FK | Consumo de serviço inexistente | rejeitado (`fk_consumo_servico`) |
| C07 | UNIQUE | Serviço com nome repetido | rejeitado (`uq_servico_nome`) |
| C08 | CHECK | Serviço com preço 0 | rejeitado (`ck_servico_preco`) |
| C09 | FK | Apagar serviço com consumos | rejeitado (`fk_consumo_servico`) |
| C10 | — | Pagamento válido | aceite |
| C11 | CHECK | Pagamento negativo | rejeitado (`ck_pagamento_valor`) |
| C12 | CHECK | Método `paypal` | rejeitado (`ck_pagamento_metodo`) |
| C13 | NOT NULL | Pagamento sem reserva | rejeitado |
| C14 | FK | Apagar reserva com pagamentos | rejeitado (`fk_pagamento_reserva`) |
| C15 | Vista (RN16) | Total da reserva 2 | 915,00 € |

No C03 a reserva 5 passa primeiro a `em_curso`, porque o trigger dos
consumos só aceita consumos em reservas em curso.

**Resultado:** C01–C15 comportam-se como esperado (15 de 15).

### 6.4 Como correr

```
psql -U postgres -d Alojamento -f sql/run_all.sql
psql -U postgres -d Alojamento -f testes/fase3_triggers_vendas.sql
psql -U postgres -d Alojamento -f testes/fase3_restricoes_vendas.sql
psql -U postgres -d Alojamento -f testes/fase3_triggers.sql
psql -U postgres -d Alojamento -f testes/fase3_roles.sql
psql -U postgres -d Alojamento -f testes/fase3_desempenho.sql
```

---

## 7. 7.5 Transações

### 7.5.1 Problema

Fazer o check-out de uma reserva são três operações: registar a hora de
saída em `reserva_quarto`, passar a reserva a `concluida` e registar o
pagamento final. Se a última falhar (por exemplo, o RN15 recusa um
pagamento acima do total), as anteriores não podem ficar gravadas, senão a
reserva fica fechada sem estar paga.

### 7.5.2 Cenário

Experiência em PostgreSQL 18.6, numa sessão `psql`, sobre a reserva 4
(estado inicial: `em_curso`, sem hora de saída, total 383,50 €, pago
100,00 €, saldo 283,50 €). A base de dados foi reposta com `run_all.sql`
antes das experiências 1 e 2.

```sql
UPDATE reserva_quarto SET data_checkout_real = LOCALTIMESTAMP WHERE id_reserva = 4;
UPDATE reserva SET estado = 'concluida' WHERE id_reserva = 4;
INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (300.00, 'cartao', 4);
```

| Experiência | Como corre | Pagamento | Esperado |
|---|---|---|---|
| 1 | Sem transação (cada comando confirmado sozinho) | 300,00 € (acima do saldo) | Os dois `UPDATE` ficam gravados; o `INSERT` falha |
| 2 | Dentro de `BEGIN … ROLLBACK` | 300,00 € (acima do saldo) | Nada fica gravado |
| 3 | Dentro de `BEGIN … COMMIT` | 283,50 € (o saldo exato) | As três operações ficam gravadas |

### 7.5.3 Resultado

| | Experiência 1 | Experiência 2 | Experiência 3 |
|---|---|---|---|
| `UPDATE`s | `UPDATE 1` e `UPDATE 1` | `UPDATE 1` e `UPDATE 1` | `UPDATE 1` e `UPDATE 1` |
| `INSERT` do pagamento | `ERROR: RN15` | `ERROR: RN15`; o comando seguinte dá `current transaction is aborted` | `INSERT 0 1` |
| Fim | (nada) | `ROLLBACK` | `COMMIT` |
| Estado da reserva 4 | `concluida`, saída registada | `em_curso`, sem saída | `concluida`, saída registada |
| Total pago / saldo | 100,00 € / 283,50 € | 100,00 € / 283,50 € | 383,50 € / 0,00 € |

Na experiência 1, cada comando foi confirmado sozinho (*autocommit*): a
reserva ficou concluída e com o cliente fora do quarto, mas sem o pagamento
final, num estado inconsistente. Na experiência 2, depois do erro o
PostgreSQL recusou mais comandos na mesma transação, e o `ROLLBACK` desfez
também os dois `UPDATE` que tinham sido aceites. Na experiência 3, as três
operações foram confirmadas juntas.

**Conclusão:** o check-out tem de ser uma transação. É a atomicidade que
garante que, se uma das operações falhar, nenhuma fica gravada.

---

## 8. 7.6 Concorrência

### 7.6.1 Problema

Em `READ COMMITTED` (nível por omissão), duas sessões que reservam o **mesmo
quarto em datas sobrepostas** no mesmo instante não veem as inserções não
confirmadas uma da outra. Um trigger que só faz `SELECT` para detetar a
sobreposição deixa ambas passar, violando RN03.

### 7.6.2 Cenário (duas sessões `psql`)

| Passo | Sessão A | Sessão B |
|---|---|---|
| 1 | `BEGIN;` | `BEGIN;` |
| 2 | `INSERT` da reserva X no quarto Q, datas D1–D2 | |
| 3 | | `INSERT` da reserva Y no mesmo quarto Q, datas sobrepostas |
| 4 | `COMMIT;` | `COMMIT;` |

### 7.6.3 Resultado

Experiência em PostgreSQL 18.6, com duas sessões `psql`, no quarto 201: a
sessão A reservou de 10 a 15 de maio (reserva 11) e a sessão B de 12 a 18 de
maio (reserva 12), com datas sobrepostas.

| | Sem bloqueio | Com bloqueio (`FOR UPDATE`) |
|---|---|---|
| `INSERT` da B | aceite de imediato | ficou parado até a A fazer `COMMIT` |
| Resultado da B | `COMMIT` aceite | rejeitada com `RN03` |
| Quarto 201 no fim | duas reservas sobrepostas | só a reserva 11 |

Sem bloqueio, a sessão B não vê a reserva da A enquanto esta não for
confirmada (`READ COMMITTED`) e a verificação não deteta a sobreposição. Com o
`FOR UPDATE`, a B espera, e depois do `COMMIT` da A já vê a reserva 11 e é
rejeitada. A versão sem bloqueio usada na experiência está em
`testes/fase3_concorrencia.sql`.

**Conclusão:** o `FOR UPDATE` no quarto é necessário para o RN03 com sessões
simultâneas; um `SELECT` sozinho não chega.

---

## 9. 7.7 Desempenho e índices

Ficheiro: `testes/fase3_desempenho.sql`.

### 7.7.1 Problema

O PostgreSQL cria índices para as chaves primárias e `UNIQUE`, mas **não**
para as chaves estrangeiras. A coluna `pagamento.id_reserva` é usada para
somar os pagamentos de uma reserva em dois sítios: na vista
`v_reserva_total` (saldo) e no trigger do RN15, que faz essa soma a cada
pagamento registado (secção 5.6.2). Sem índice, encontrar os pagamentos de
uma reserva obriga a ler a tabela inteira (*Seq Scan*).

Em `consumo` o problema não existe: a chave primária `(id_reserva, n_seq)`
começa por `id_reserva`, e o seu índice já serve para procurar por reserva.

### 7.7.2 Cenário

- **Dados sintéticos:** 100 000 reservas (marcadas com
  `observacoes = 'sintetica'`) e 400 000 pagamentos (4 por reserva), gerados
  com `generate_series`. O trigger do RN15 é desligado só durante a carga,
  porque as reservas sintéticas não têm quartos (total 0).
- **Medições** sobre uma reserva sintética do meio, com
  `EXPLAIN (ANALYZE)`, antes e depois de
  `CREATE INDEX idx_pagamento_reserva ON pagamento (id_reserva)`:
  - **M1:** total pago de uma reserva (a soma que o trigger do RN15 faz);
  - **M2:** saldo de uma reserva pela vista `v_reserva_total`;
  - **M3:** registar um pagamento na reserva 4 (o trigger do RN15 corre).
- Tudo corre numa transação terminada em `ROLLBACK`: os dados sintéticos
  não ficam gravados.

### 7.7.3 Resultado

PostgreSQL 18.6, Windows, 22/12/2026. Os tempos absolutos dependem da
máquina; o que interessa é a ordem de grandeza e o plano usado.

| Medição | Sem índice | Com índice | Ganho |
|---|---|---|---|
| M1: total pago de uma reserva | 59,78 ms (*Parallel Seq Scan*) | 0,105 ms (*Index Scan*) | ~570× |
| M2: saldo pela vista | 205,62 ms (*Parallel Seq Scan* em `pagamento`) | 0,161 ms (*Index Scan*) | ~1 280× |
| M3: registar um pagamento (trigger RN15) | 219,92 ms | 2,17 ms | ~100× |

Sem índice, o PostgreSQL lê os 400 000 pagamentos para encontrar os 4 da
reserva pedida. Com índice, vai diretamente a eles. A M3 mostra que o
índice não acelera só consultas: sem ele, **cada pagamento** demorava um
quinto de segundo, porque o trigger do RN15 tinha de percorrer a tabela
inteira.

**Custo do índice:** ocupa espaço e torna um pouco mais lentos os `INSERT`
e `UPDATE` em `pagamento`, porque também tem de ser atualizado. Como os
pagamentos são procurados por reserva muito mais vezes do que são
escritos, o ganho compensa.

**Conclusão:** o índice `idx_pagamento_reserva` passou a fazer parte do
esquema (`sql/servicos_pagamentos.sql`). No script de desempenho, é apagado
no início da transação para medir o "antes", e o `ROLLBACK` repõe-no.