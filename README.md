# BDAD 2026/27 — Base de dados de Alojamento Local

Projeto prático da UC de **Bases de Dados (BDAD)**, Engenharia Informática, UFP, 3º ano, 1º semestre. Docente: José Torres.

## Contexto escolhido

**Contexto A — Alojamento local / Hotel.**

## Grupo

| Nome | GitHub |
|---|---|
| Diogo Vicente | [DiogoVicente8](https://github.com/DiogoVicente8) |
| João Reis | [joaoreis2121](https://github.com/joaoreis2121) |

## Objetivo e âmbito

Desenvolver uma base de dados relacional em PostgreSQL para uma pequena unidade de alojamento local, que permita gerir quartos, clientes, reservas, ocupação, serviços e pagamentos, e responder a perguntas como "que quartos estão livres entre duas datas?" ou "qual o saldo de cada reserva?".

O âmbito detalhado (o que está dentro e fora, pressupostos e glossário) está em [`docs/fase1.md`](docs/fase1.md).

## Organização do trabalho

O projeto desenvolve-se em três fases incrementais, todas neste repositório. Cada entrega corresponde a uma release/tag Git.

| Fase | Trabalho principal | Tag | Estado |
|---|---|---|---|
| 1 | Análise e modelação conceptual | `v1.0` | documentação e modelo conceptual concluídos; tag existente `v1.0-e1` |
| 2 | Projeto lógico e implementação | `v2.0` | requisitos 6.1–6.5 cumpridos; revisão final; tag existente `v2.0-e2` |
| 3 | Exploração, controlo de acesso e testes | `v3.0` | requisitos 7.1–7.7 concluídos: triggers do núcleo, roles, vistas do auditor e concorrência (Diogo); triggers das vendas, transações, desempenho/índices e revisão Q08–Q14 (João); tag `v3.0` por criar |

## Modelo conceptual

O modelo conceptual (Fase 1) está representado em **notação de Chen** em [`modelos/modelo_conceptual.drawio`](modelos/modelo_conceptual.drawio) (editável) e [`modelos/modelo_conceptual.png`](modelos/modelo_conceptual.png). Abaixo está uma versão equivalente em Mermaid, para consulta rápida diretamente no GitHub.

```mermaid
erDiagram
    tipo_quarto ||--o{ quarto : classifica
    cliente ||--o{ reserva : faz
    funcionario ||--o{ reserva : regista
    reserva ||--|{ reserva_quarto : inclui
    quarto ||--o{ reserva_quarto : "e reservado em"
    reserva ||--o{ pagamento : tem
    reserva ||--o{ consumo : "tem (identificador)"
    servico ||--o{ consumo : "refere-se a"

    tipo_quarto {
        INTEGER id_tipo PK
        VARCHAR nome
        TEXT descricao
        INTEGER capacidade_max
        NUMERIC preco_base_noite
    }

    quarto {
        INTEGER numero PK
        INTEGER andar
        VARCHAR estado
        INTEGER id_tipo FK
    }

    cliente {
        INTEGER id_cliente PK
        VARCHAR nome
        VARCHAR n_documento UK
        VARCHAR nif UK
        VARCHAR email
        VARCHAR telefone
        VARCHAR nacionalidade
    }

    funcionario {
        INTEGER id_funcionario PK
        VARCHAR nome
        VARCHAR funcao
    }

    reserva {
        INTEGER id_reserva PK
        DATE data_criacao
        DATE data_entrada_prev
        DATE data_saida_prev
        VARCHAR estado
        TEXT observacoes
        INTEGER id_cliente FK
        INTEGER id_funcionario FK
    }

    reserva_quarto {
        INTEGER id_reserva PK, FK
        INTEGER numero_quarto PK, FK
        NUMERIC preco_noite
        INTEGER n_hospedes
        TIMESTAMP data_checkin_real
        TIMESTAMP data_checkout_real
    }

    servico {
        INTEGER id_servico PK
        VARCHAR nome
        TEXT descricao
        NUMERIC preco_unitario
        BOOLEAN ativo
    }

    pagamento {
        INTEGER id_pagamento PK
        TIMESTAMP data_hora
        NUMERIC valor
        VARCHAR metodo
        INTEGER id_reserva FK
    }

    consumo {
        INTEGER id_reserva PK, FK
        INTEGER n_seq PK
        TIMESTAMP data_hora
        INTEGER quantidade
        NUMERIC preco_unitario
        INTEGER id_servico FK
    }
```

Notas: no Mermaid o relacionamento `INCLUI` aparece como entidade associativa (não suporta atributos em relacionamentos), `CONSUMO` é uma entidade fraca de `RESERVA` (linha contínua) e `total` é um atributo derivado. Os tipos indicados são domínios conceptuais, não tipos SQL. Detalhes em [`modelos/modelo_conceptual_mermaid.md`](modelos/modelo_conceptual_mermaid.md) e [`docs/fase1.md`](docs/fase1.md).

## Estrutura do repositório

```text
.
├── README.md
├── docs/
│   ├── fase1.md
│   ├── fase2.md                     # mapeamento, normalização, regras e validação
│   └── fase3.md                     # consultas, roles, triggers, testes, transações, concorrência e desempenho
├── modelos/
│   ├── modelo_conceptual.drawio     # modelo principal de Chen (draw.io)
│   ├── modelo_conceptual.png
│   ├── modelo_conceptual_mermaid.md
│   └── modelo_relacional.md         # nove tabelas e catálogo dos domínios
├── sql/
│   ├── drop.sql                     # apaga as tabelas e os privilégios das roles (não apaga as roles)
│   ├── Table.sql                    # núcleo (Diogo)
│   ├── servicos_pagamentos.sql      # vendas e índice idx_pagamento_reserva (João)
│   ├── vistas.sql
│   ├── triggers.sql                 # triggers do núcleo (Diogo)
│   ├── triggers_vendas.sql          # triggers das vendas (João)
│   ├── roles.sql                    # roles e vistas do auditor (Diogo)
│   ├── run_all.sql                  # recriação e povoamento numa transação
│   └── consultas.sql                # Q01–Q14 (Q01–Q07 Diogo; Q08–Q14 João)
├── dados/
│   ├── povoamento_nucleo.sql
│   └── povoamento_servicos.sql
└── testes/                          # Fase 3
    ├── fase3_triggers.sql           # T01–T14
    ├── fase3_roles.sql              # R01–R10
    ├── fase3_triggers_vendas.sql    # V01–V10
    ├── fase3_restricoes_vendas.sql  # C01–C15
    ├── fase3_desempenho.sql         # índice em pagamento(id_reserva): antes e depois
    └── fase3_concorrencia.sql       # RN03 sem bloqueio (só para a experiência)
```

## Documentação por fase

- **Fase 1 (v1.0):** [`docs/fase1.md`](docs/fase1.md)
  - Análise e âmbito, glossário
  - Requisitos de dados (RD01–RD14)
  - Regras de negócio (RN01–RN16)
  - Atores e necessidades de acesso
  - Necessidades de informação (Q01–Q14)
  - Modelo conceptual ER (notação de Chen)
  - Rastreabilidade

- **Fase 2:** [`docs/fase2.md`](docs/fase2.md), com a auditoria dos requisitos 6.1–6.5 e as limitações previstas para a Fase 3.
- **Fase 3:** [`docs/fase3.md`](docs/fase3.md), com a revisão das consultas, roles e vistas do auditor, triggers do núcleo e das vendas, testes de integridade e as experiências de transações, concorrência e desempenho.
- **Modelo relacional:** [`modelos/modelo_relacional.md`](modelos/modelo_relacional.md).

A entrega da Fase 2 corresponde às secções 6.1–6.5 do enunciado: modelo
relacional, normalização, implementação, povoamento e início das consultas.
Não é obrigatório concluir Q01–Q14 nesta fase; as consultas já existentes
foram preservadas. Os testes formais passaram para a Fase 3 (`testes/`).

## Como reproduzir a base de dados e executar as consultas

Instalar **PostgreSQL 18** com o servidor e as ferramentas de linha de comandos
`psql` e `createdb` (validação efetuada em 18.6). Iniciar o servidor e disponibilizar
a pasta `bin` no `PATH`, ou usar o caminho completo dos executáveis. No Windows,
é normalmente `C:\Program Files\PostgreSQL\18\bin`. O pgAdmin é opcional;
os scripts com comandos `\ir` e `\set` devem ser executados em `psql`,
não diretamente no Query Tool do pgAdmin.

Executar os comandos seguintes **na raiz do repositório**. Usar um utilizador
com permissões para criar a base, os objetos e as roles (por exemplo `postgres`).
Adaptar `-U postgres` à instalação; se necessário, acrescentar
`-h localhost -p 5432`. A palavra-passe é solicitada pelo cliente, não fica
guardada nos scripts.

A base de dados **`Alojamento` deve existir antes da execução**. Criá-la uma
única vez, se ainda não existir:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\createdb.exe" -U postgres -E UTF8 Alojamento
```

Recriar as tabelas do projeto e carregar todos os dados:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -v ON_ERROR_STOP=1 -U postgres -d Alojamento -f sql/run_all.sql
```

`run_all.sql` executa, por esta ordem, numa transação com `ON_ERROR_STOP`:

1. `sql/drop.sql` — remove as tabelas anteriores (e as vistas e triggers que dependem delas) e retira os privilégios das roles nesta base de dados (`DROP OWNED BY`). As roles **não** são apagadas.
2. `sql/Table.sql` — cria as seis tabelas do núcleo.
3. `sql/servicos_pagamentos.sql` — cria as três tabelas de vendas e o índice `idx_pagamento_reserva`.
4. `sql/vistas.sql` — cria `v_reserva_total`.
5. `dados/povoamento_nucleo.sql` — tipos, quartos, clientes, funcionários e reservas.
6. `dados/povoamento_servicos.sql` — serviços, consumos e pagamentos.
7. `sql/triggers.sql` — triggers do núcleo (RN03, RN04, RN06, RN10, RN11), criados **depois** dos dados.
8. `sql/triggers_vendas.sql` — triggers das vendas (RN11/RN12, RN13, `n_seq` automático, RN14, RN15), também depois dos dados.
9. `sql/roles.sql` — cria as roles `rececionista`, `gestor` e `auditor` **só se ainda não existirem**, as vistas do auditor e os privilégios.

**Roles.** As roles (`rececionista`, `gestor`, `auditor`) são globais ao servidor
PostgreSQL, não pertencem a uma base de dados. Por isso o `run_all.sql` não as
apaga: cria-as se não existirem e, em cada recriação, volta a atribuir-lhes os
privilégios. Assim, o script funciona mesmo que outra base de dados do mesmo
servidor use roles com estes nomes. O utilizador que corre o script precisa de
permissão para criar roles.

O script começa com `\encoding UTF8`, para que os dados e as mensagens dos
triggers fiquem com os acentos corretos quando é corrido em Windows.

**Windows (acentos).** Os dados ficam sempre gravados em UTF-8, mas a consola do
Windows pode mostrar os acentos estragados (por exemplo `GarcÃ­a`). Não afeta a
base de dados. Para ver o texto certo, correr antes, no PowerShell:

```powershell
chcp 65001
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$env:PGCLIENTENCODING = "UTF8"
```

Pode repetir-se o comando de recriação: os IDs voltam ao início e os dados
ficam iguais. Se ocorrer um erro, a transação não é confirmada. Não repetir
isoladamente os INSERT de povoamento sobre dados já carregados.

Executar as consultas Q01–Q14:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -v ON_ERROR_STOP=1 -U postgres -d Alojamento -f sql/consultas.sql
```

Q01–Q03 têm parâmetros de exemplo nas CTE `parametros`. Q06 usa noites reais,
o inventário total e a referência fixa `2026-11-14`; alterar a referência e o
intervalo (início no primeiro dia do mês) para outra análise. Q07 considera
estadias concluídas por quarto. Q11 depende de `CURRENT_DATE`. Q13 mede
cancelamentos pelo mês de criação da reserva, pois não se guarda a data do
cancelamento. Estas interpretações estão detalhadas na documentação da Fase 2.

Correr os testes da Fase 3 (com a base já criada pelo `run_all.sql`). Cada ficheiro
termina em `ROLLBACK` e imprime uma linha `OK` ou `FALHOU` por teste:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -U postgres -d Alojamento -f testes/fase3_triggers.sql
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -U postgres -d Alojamento -f testes/fase3_roles.sql
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -U postgres -d Alojamento -f testes/fase3_triggers_vendas.sql
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -U postgres -d Alojamento -f testes/fase3_restricoes_vendas.sql
```

Medir o efeito do índice em `pagamento(id_reserva)`: gera 100 000 reservas e
400 000 pagamentos sintéticos e mostra os planos com `EXPLAIN ANALYZE` antes e
depois do índice. Também termina em `ROLLBACK`:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -X -U postgres -d Alojamento -f testes/fase3_desempenho.sql
```

`testes/fase3_concorrencia.sql` **não** é um teste automático: substitui a função do
RN03 por uma versão sem bloqueio, para a experiência com duas sessões descrita em
`docs/fase3.md`. Depois da experiência, repor tudo com `sql/run_all.sql`.

**Validação anterior realizada em 14/11/2026 numa instância isolada:** PostgreSQL 18.6, recriação completa duas
vezes e Q01–Q14 executadas, com totais e saldos conferidos. Os dados são fictícios e representam uma fotografia de
14/11/2026: 4 tipos, 15 quartos, 9 clientes, 4 funcionários, 10 reservas,
11 associações reserva/quarto, 7 serviços, 13 consumos e 8 pagamentos: **81
registos nas nove tabelas**. O utilizador confirmou também a criação, o
povoamento, a vista, Q08–Q14 e os totais/saldos das dez reservas na base local
`Alojamento`.

As regras que exigem validação entre tabelas ou de transições estão identificadas em
`docs/fase2.md`. Na Fase 3, as regras do núcleo (RN03, RN04, RN06, RN10 e RN11) passaram
a ser garantidas por triggers, o controlo de acesso por roles e vistas do auditor, e a
concorrência do RN03 foi demonstrada com e sem bloqueio (ver `docs/fase3.md`). As regras
das vendas (RN11/RN12, RN13, RN14 e RN15) passaram também a ser garantidas por triggers;
o check-out foi demonstrado como transação atómica e o índice em `pagamento(id_reserva)`
foi medido com dados sintéticos e incluído no esquema.

**Validação da Fase 3 (23/12/2026, PostgreSQL 18.6, Windows):** recriação com
`run_all.sql` e testes T01–T14, V01–V10 e C01–C15 executados, todos com `OK`
(39 de 39). Os testes R01–R10 foram validados pelo Diogo.

**Validação da correção das roles (27/12/2026, PostgreSQL 18.6, Windows):** o
`run_all.sql` foi executado duas vezes seguidas na base `Alojamento`, com uma
segunda base no mesmo servidor a usar as mesmas roles, sem qualquer erro.

## Ferramentas

- diagrams.net/draw.io: modelo conceptual principal em notação de Chen
- Mermaid: diagramas auxiliares para consulta no GitHub
- Markdown: documentação
- PostgreSQL, `psql` e pgAdmin: implementação e testes
- Git e GitHub: versionamento e entregas