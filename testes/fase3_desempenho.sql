-- =====================================================================
-- Fase 3 (7.7) - Desempenho e índices
-- Índice em pagamento(id_reserva): medição antes e depois, com EXPLAIN ANALYZE
--
-- Correr depois de run_all.sql:
--   psql -U postgres -d Alojamento -f testes/fase3_desempenho.sql
-- Tudo corre numa transação que termina em ROLLBACK: os dados sintéticos
-- e o índice criado aqui não ficam gravados.
--
-- Porquê este índice: o PostgreSQL cria índices para as chaves primárias
-- e UNIQUE, mas não para as chaves estrangeiras. A coluna
-- pagamento.id_reserva é usada para somar os pagamentos de uma reserva:
-- na vista v_reserva_total (saldo) e no trigger do RN15, a cada pagamento.
-- =====================================================================

\encoding UTF8
\timing on

BEGIN;

DROP INDEX IF EXISTS idx_pagamento_reserva;

-- ------------------------------------------------------------------
-- 1. Dados sintéticos: 100 000 reservas e 400 000 pagamentos
-- O trigger do RN15 é desligado só durante a carga: as reservas
-- sintéticas não têm quartos (total 0) e seriam todas rejeitadas.
-- ------------------------------------------------------------------
ALTER TABLE pagamento DISABLE TRIGGER trg_pagamento_validar;

INSERT INTO reserva (data_criacao, data_entrada_prev, data_saida_prev, estado,
                     observacoes, id_cliente, id_funcionario)
SELECT DATE '2020-01-01' + (g % 2000),
       DATE '2020-01-10' + (g % 2000),
       DATE '2020-01-12' + (g % 2000),
       'concluida', 'sintetica', 1 + g % 8, 1 + g % 3
  FROM generate_series(1, 100000) AS g;

-- 4 pagamentos por reserva sintética. Os ids vêm da própria tabela, porque
-- a sequência não volta atrás com ROLLBACK e os números podem não começar em 11.
INSERT INTO pagamento (data_hora, valor, metodo, id_reserva)
SELECT TIMESTAMP '2020-01-12 10:00' + (r.id_reserva % 2000) * INTERVAL '1 day',
       10 + ((r.id_reserva + n) % 90),
       (ARRAY['numerario', 'cartao', 'transferencia', 'mbway'])[n],
       r.id_reserva
  FROM reserva r
 CROSS JOIN generate_series(1, 4) AS n
 WHERE r.observacoes = 'sintetica';

ALTER TABLE pagamento ENABLE TRIGGER trg_pagamento_validar;
ANALYZE reserva;
ANALYZE pagamento;

SELECT COUNT(*) AS reservas FROM reserva;
SELECT COUNT(*) AS pagamentos FROM pagamento;

-- Reserva usada nas medições: a do meio das sintéticas (guardada em :alvo).
SELECT id_reserva AS alvo
  FROM reserva WHERE observacoes = 'sintetica'
 ORDER BY id_reserva OFFSET 50000 LIMIT 1 \gset
\echo 'Reserva usada nas medições:' :alvo

-- ------------------------------------------------------------------
-- 2. ANTES do índice
-- ------------------------------------------------------------------
\echo '===== ANTES DO ÍNDICE ====='

\echo '--- M1: total pago de uma reserva (a soma que o trigger do RN15 faz)'
EXPLAIN (ANALYZE, BUFFERS)
SELECT COALESCE(SUM(valor), 0) FROM pagamento WHERE id_reserva = :alvo;

\echo '--- M2: saldo de uma reserva pela vista'
EXPLAIN (ANALYZE)
SELECT * FROM v_reserva_total WHERE id_reserva = :alvo;

\echo '--- M3: registar um pagamento (o trigger do RN15 corre)'
INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (10.00, 'cartao', 4);

-- ------------------------------------------------------------------
-- 3. Criar o índice
-- ------------------------------------------------------------------
\echo '===== CRIAR O ÍNDICE ====='
CREATE INDEX idx_pagamento_reserva ON pagamento (id_reserva);
ANALYZE pagamento;

-- ------------------------------------------------------------------
-- 4. DEPOIS do índice (as mesmas três medições)
-- ------------------------------------------------------------------
\echo '===== DEPOIS DO ÍNDICE ====='

\echo '--- M1: total pago de uma reserva'
EXPLAIN (ANALYZE, BUFFERS)
SELECT COALESCE(SUM(valor), 0) FROM pagamento WHERE id_reserva = :alvo;

\echo '--- M2: saldo de uma reserva pela vista'
EXPLAIN (ANALYZE)
SELECT * FROM v_reserva_total WHERE id_reserva = :alvo;

\echo '--- M3: registar um pagamento'
INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (10.00, 'cartao', 4);

ROLLBACK;