-- =====================================================================
-- Fase 3 (7.4) - Testes às restrições declarativas das vendas
-- servico, consumo e pagamento: PK, UNIQUE, FK, NOT NULL e CHECK
-- (revisão dos testes da Fase 2, agora com os triggers ativos)
--
-- Correr depois de run_all.sql:
--   psql -U postgres -d Alojamento -f testes/fase3_restricoes_vendas.sql
-- Cada teste imprime "Cxx OK" ou "Cxx FALHOU". Termina em ROLLBACK:
-- nada fica gravado.
--
-- Reservas: 4 = em_curso, 5 = confirmada, 9 = concluida (com pagamento)
-- Serviços: 1 = Pequeno-almoço, 7 = Late check-out (tem consumos)
-- =====================================================================

\encoding UTF8

BEGIN;

-- ============================== consumo ==============================

-- C01: consumo válido, com n_seq e preço indicados -> ACEITE
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, n_seq, quantidade, preco_unitario, id_servico)
    VALUES (4, 10, 1, 12.00, 2);
    RAISE NOTICE 'C01 OK - aceite';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'C01 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- C02: n_seq repetido na mesma reserva -> REJEITADO (pk_consumo)
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, n_seq, quantidade, id_servico) VALUES (4, 1, 1, 2);
    RAISE NOTICE 'C02 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%pk_consumo%' THEN RAISE NOTICE 'C02 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C02 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C03: o mesmo n_seq noutra reserva -> ACEITE (n_seq é chave parcial)
-- A reserva 5 passa a em_curso para poder ter consumos (RN12).
DO $$
BEGIN
    UPDATE reserva SET estado = 'em_curso' WHERE id_reserva = 5;
    INSERT INTO consumo (id_reserva, n_seq, quantidade, id_servico) VALUES (5, 1, 1, 2);
    RAISE NOTICE 'C03 OK - aceite (n_seq 1 existe na reserva 4 e na 5)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'C03 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- C04: quantidade 0 -> REJEITADO (ck_consumo_quantidade)
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, quantidade, id_servico) VALUES (4, 0, 2);
    RAISE NOTICE 'C04 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%ck_consumo_quantidade%' THEN RAISE NOTICE 'C04 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C04 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C05: consumo de uma reserva inexistente -> REJEITADO (fk_consumo_reserva)
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, n_seq, quantidade, preco_unitario, id_servico)
    VALUES (999, 1, 1, 12.00, 2);
    RAISE NOTICE 'C05 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%fk_consumo_reserva%' THEN RAISE NOTICE 'C05 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C05 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C06: consumo de um serviço inexistente -> REJEITADO (fk_consumo_servico)
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, quantidade, preco_unitario, id_servico)
    VALUES (4, 1, 12.00, 999);
    RAISE NOTICE 'C06 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%fk_consumo_servico%' THEN RAISE NOTICE 'C06 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C06 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- ============================== servico ==============================

-- C07: serviço com nome repetido -> REJEITADO (uq_servico_nome)
DO $$
BEGIN
    INSERT INTO servico (nome, preco_unitario) VALUES ('Lavandaria', 5.00);
    RAISE NOTICE 'C07 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%uq_servico_nome%' THEN RAISE NOTICE 'C07 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C07 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C08: serviço com preço 0 -> REJEITADO (ck_servico_preco)
DO $$
BEGIN
    INSERT INTO servico (nome, preco_unitario) VALUES ('Oferta', 0);
    RAISE NOTICE 'C08 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%ck_servico_preco%' THEN RAISE NOTICE 'C08 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C08 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C09: apagar um serviço que tem consumos -> REJEITADO (fk_consumo_servico)
DO $$
BEGIN
    DELETE FROM servico WHERE id_servico = 7;
    RAISE NOTICE 'C09 FALHOU - foi apagado';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%fk_consumo_servico%' THEN RAISE NOTICE 'C09 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C09 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- ============================= pagamento =============================

-- C10: pagamento válido -> ACEITE
DO $$
BEGIN
    INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (10.00, 'mbway', 4);
    RAISE NOTICE 'C10 OK - aceite';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'C10 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- C11: pagamento com valor negativo -> REJEITADO (ck_pagamento_valor)
DO $$
BEGIN
    INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (-10, 'cartao', 4);
    RAISE NOTICE 'C11 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%ck_pagamento_valor%' THEN RAISE NOTICE 'C11 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C11 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C12: método de pagamento fora do conjunto -> REJEITADO (ck_pagamento_metodo)
DO $$
BEGIN
    INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (10, 'paypal', 4);
    RAISE NOTICE 'C12 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%ck_pagamento_metodo%' THEN RAISE NOTICE 'C12 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C12 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C13: pagamento sem reserva -> REJEITADO (NOT NULL)
DO $$
BEGIN
    INSERT INTO pagamento (valor, metodo) VALUES (10, 'cartao');
    RAISE NOTICE 'C13 FALHOU - foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%not-null%' THEN RAISE NOTICE 'C13 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C13 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- C14: apagar uma reserva que tem pagamentos -> REJEITADO (fk_pagamento_reserva)
-- Tiram-se primeiro os quartos e os consumos, para isolar o efeito do pagamento.
DO $$
BEGIN
    DELETE FROM reserva_quarto WHERE id_reserva = 9;
    DELETE FROM consumo WHERE id_reserva = 9;
    DELETE FROM reserva WHERE id_reserva = 9;
    RAISE NOTICE 'C14 FALHOU - foi apagada';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%fk_pagamento_reserva%' THEN RAISE NOTICE 'C14 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'C14 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- ============================== vista ===============================

-- C15: a vista calcula o total da reserva 2 (RN16): 700.00 + 215.00 = 915.00
DO $$
DECLARE t NUMERIC;
BEGIN
    SELECT total INTO t FROM v_reserva_total WHERE id_reserva = 2;
    IF t = 915.00 THEN RAISE NOTICE 'C15 OK - total da reserva 2 = %', t;
    ELSE RAISE NOTICE 'C15 FALHOU - total da reserva 2 = %', t; END IF;
END $$;

ROLLBACK;