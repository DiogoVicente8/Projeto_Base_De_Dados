-- =====================================================================
-- Fase 3 (7.4) - Testes aos triggers das vendas
-- RN11/RN12, RN13, n_seq automático, RN14, RN15
--
-- Correr depois de run_all.sql:
--   psql -U postgres -d Alojamento -f testes/fase3_triggers_vendas.sql
-- Cada teste imprime "Vxx OK" ou "Vxx FALHOU". Termina em ROLLBACK:
-- nada fica gravado.
--
-- Reservas: 4 = em_curso, 1 = concluida, 5 = confirmada, 6 = cancelada
-- Serviços: 1 = Pequeno-almoço (8.50, ativo), 7 = Late check-out (inativo)
-- =====================================================================

\encoding UTF8

BEGIN;

-- ======================= RN11/RN12, RN13, n_seq =======================

-- V01: consumo válido sem preço nem n_seq -> ACEITE, preenchidos pelo trigger
DO $$
DECLARE esperado INTEGER; c consumo%ROWTYPE;
BEGIN
    SELECT COALESCE(MAX(n_seq), 0) + 1 INTO esperado FROM consumo WHERE id_reserva = 4;
    INSERT INTO consumo (id_reserva, quantidade, id_servico)
    VALUES (4, 2, 1) RETURNING * INTO c;
    IF c.n_seq = esperado AND c.preco_unitario = 8.50 THEN
        RAISE NOTICE 'V01 OK - aceite com n_seq % e preço % (preenchidos pelo trigger)', c.n_seq, c.preco_unitario;
    ELSE
        RAISE NOTICE 'V01 FALHOU - n_seq % / preço %', c.n_seq, c.preco_unitario;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'V01 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- V02: consumo numa reserva concluída -> REJEITADO
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, quantidade, id_servico) VALUES (1, 1, 1);
    RAISE NOTICE 'V02 FALHOU - o consumo foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN12%' THEN RAISE NOTICE 'V02 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V02 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- V03: consumo numa reserva cancelada (RN11) -> REJEITADO
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, quantidade, id_servico) VALUES (6, 1, 1);
    RAISE NOTICE 'V03 FALHOU - o consumo foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN12%' THEN RAISE NOTICE 'V03 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V03 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- V04: consumo numa reserva só confirmada (ainda sem check-in) -> REJEITADO
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, quantidade, id_servico) VALUES (5, 1, 1);
    RAISE NOTICE 'V04 FALHOU - o consumo foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN12%' THEN RAISE NOTICE 'V04 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V04 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- V05: consumo de um serviço inativo -> REJEITADO
DO $$
BEGIN
    INSERT INTO consumo (id_reserva, quantidade, id_servico) VALUES (4, 1, 7);
    RAISE NOTICE 'V05 FALHOU - o consumo foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN12%' THEN RAISE NOTICE 'V05 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V05 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- V06: mudar o preço do serviço não altera consumos já feitos (RN13) -> ACEITE
DO $$
DECLARE antes NUMERIC; depois NUMERIC;
BEGIN
    SELECT SUM(quantidade * preco_unitario) INTO antes FROM consumo WHERE id_servico = 1;
    UPDATE servico SET preco_unitario = 9.90 WHERE id_servico = 1;
    SELECT SUM(quantidade * preco_unitario) INTO depois FROM consumo WHERE id_servico = 1;
    IF antes = depois THEN
        RAISE NOTICE 'V06 OK - os consumos antigos mantêm o preço (receita % antes e depois)', antes;
    ELSE
        RAISE NOTICE 'V06 FALHOU - receita mudou de % para %', antes, depois;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'V06 FALHOU - erro: %', SQLERRM;
END $$;

-- ============================ RN14, RN15 ============================

-- V07: pagamento com data no futuro -> REJEITADO
DO $$
BEGIN
    INSERT INTO pagamento (data_hora, valor, metodo, id_reserva)
    VALUES (LOCALTIMESTAMP + INTERVAL '1 day', 10, 'cartao', 4);
    RAISE NOTICE 'V07 FALHOU - o pagamento foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN14%' THEN RAISE NOTICE 'V07 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V07 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- V08: pagamento 1 cêntimo acima do que falta pagar -> REJEITADO
DO $$
DECLARE falta NUMERIC;
BEGIN
    SELECT saldo INTO falta FROM v_reserva_total WHERE id_reserva = 4;
    INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (falta + 0.01, 'cartao', 4);
    RAISE NOTICE 'V08 FALHOU - o pagamento foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN15%' THEN RAISE NOTICE 'V08 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V08 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- V09: pagamento exatamente igual ao que falta (caso limite) -> ACEITE
DO $$
DECLARE falta NUMERIC; s NUMERIC;
BEGIN
    SELECT saldo INTO falta FROM v_reserva_total WHERE id_reserva = 4;
    INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (falta, 'cartao', 4);
    SELECT saldo INTO s FROM v_reserva_total WHERE id_reserva = 4;
    RAISE NOTICE 'V09 OK - aceite (pagou %, saldo ficou %)', falta, s;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'V09 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- V10: alterar um pagamento para um valor acima do total -> REJEITADO
DO $$
BEGIN
    UPDATE pagamento SET valor = 10000 WHERE id_reserva = 7;
    RAISE NOTICE 'V10 FALHOU - a alteração foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN15%' THEN RAISE NOTICE 'V10 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'V10 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

ROLLBACK;