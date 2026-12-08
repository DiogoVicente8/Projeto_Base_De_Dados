-- =====================================================================
-- Fase 3 (7.4) - Testes aos triggers do núcleo
-- RN03, RN04, RN06, RN10, RN11
--
-- Como correr (depois de run_all.sql e triggers_nucleo.sql):
--   psql -U postgres -d Alojamento -f testes/fase3_triggers_nucleo.sql
--
-- Cada teste imprime uma linha:
--   T01 OK ...      -> o trigger comportou-se como esperado
--   T01 FALHOU ...  -> comportamento diferente do esperado
--
-- Tudo corre numa transação que termina em ROLLBACK, por isso os dados
-- de teste (reservas em 2030) NÃO ficam na base de dados.
-- =====================================================================

BEGIN;

-- Funções auxiliares (temporárias: desaparecem quando a sessão acaba)

-- Cria uma reserva de teste e devolve o id.
CREATE FUNCTION pg_temp.nova_reserva(p_entrada DATE, p_saida DATE,
                                     p_estado VARCHAR DEFAULT 'confirmada')
RETURNS INTEGER AS $$
    INSERT INTO reserva (data_entrada_prev, data_saida_prev, estado,
                         id_cliente, id_funcionario)
    VALUES (p_entrada, p_saida, p_estado,
            (SELECT MIN(id_cliente)     FROM cliente),
            (SELECT MIN(id_funcionario) FROM funcionario))
    RETURNING id_reserva;
$$ LANGUAGE sql;

-- Liga um quarto a uma reserva.
CREATE FUNCTION pg_temp.liga(p_reserva INTEGER, p_quarto INTEGER,
                             p_hospedes INTEGER DEFAULT 1)
RETURNS VOID AS $$
    INSERT INTO reserva_quarto (id_reserva, numero_quarto, preco_noite, n_hospedes)
    VALUES (p_reserva, p_quarto, 50, p_hospedes);
$$ LANGUAGE sql;

-- Quartos usados:  201 = duplo (cap. 2)   103 = individual (cap. 1)
--                  202 = duplo            105 = em manutenção


-- ============================== RN03 ==============================

-- T01: duas reservas sobrepostas no mesmo quarto -> REJEITADO
DO $$
DECLARE a INTEGER; b INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-03-10', '2030-03-15');
    PERFORM pg_temp.liga(a, 201);
    b := pg_temp.nova_reserva('2030-03-12', '2030-03-18');
    PERFORM pg_temp.liga(b, 201);
    RAISE NOTICE 'T01 FALHOU - a sobreposição foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN03%' THEN RAISE NOTICE 'T01 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T01 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- T02: entrada no mesmo dia em que a outra reserva sai -> ACEITE
DO $$
DECLARE a INTEGER; b INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-03-10', '2030-03-15');
    PERFORM pg_temp.liga(a, 201);
    b := pg_temp.nova_reserva('2030-03-15', '2030-03-18');
    PERFORM pg_temp.liga(b, 201);
    RAISE NOTICE 'T02 OK - aceite (saída e entrada no mesmo dia)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T02 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- T03: sobreposição com uma reserva CANCELADA -> ACEITE
DO $$
DECLARE a INTEGER; b INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-04-10', '2030-04-15', 'cancelada');
    PERFORM pg_temp.liga(a, 201);
    b := pg_temp.nova_reserva('2030-04-12', '2030-04-18');
    PERFORM pg_temp.liga(b, 201);
    RAISE NOTICE 'T03 OK - aceite (a outra reserva está cancelada)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T03 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- T04: alterar as datas de uma reserva para passar a sobrepor -> REJEITADO
DO $$
DECLARE a INTEGER; b INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-05-10', '2030-05-15');
    PERFORM pg_temp.liga(a, 201);
    b := pg_temp.nova_reserva('2030-05-20', '2030-05-25');
    PERFORM pg_temp.liga(b, 201);
    UPDATE reserva SET data_entrada_prev = '2030-05-12' WHERE id_reserva = b;
    RAISE NOTICE 'T04 FALHOU - a alteração de datas foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN03%' THEN RAISE NOTICE 'T04 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T04 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- T05: reativar uma reserva cancelada que passaria a sobrepor -> REJEITADO
DO $$
DECLARE a INTEGER; b INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-06-10', '2030-06-15', 'cancelada');
    PERFORM pg_temp.liga(a, 201);
    b := pg_temp.nova_reserva('2030-06-12', '2030-06-18');
    PERFORM pg_temp.liga(b, 201);
    UPDATE reserva SET estado = 'confirmada' WHERE id_reserva = a;
    RAISE NOTICE 'T05 FALHOU - a reativação foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN03%' THEN RAISE NOTICE 'T05 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T05 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;


-- ============================== RN04 ==============================

-- T06: quarto em manutenção (105) -> REJEITADO
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-07-10', '2030-07-12');
    PERFORM pg_temp.liga(a, 105);
    RAISE NOTICE 'T06 FALHOU - o quarto em manutenção foi aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN04%' THEN RAISE NOTICE 'T06 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T06 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- T07: quarto operacional -> ACEITE
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-07-10', '2030-07-12');
    PERFORM pg_temp.liga(a, 103);
    RAISE NOTICE 'T07 OK - aceite (quarto operacional)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T07 FALHOU - foi rejeitado: %', SQLERRM;
END $$;


-- ============================== RN06 ==============================

-- T08: 2 hóspedes num quarto individual (capacidade 1) -> REJEITADO
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-08-10', '2030-08-12');
    PERFORM pg_temp.liga(a, 103, 2);
    RAISE NOTICE 'T08 FALHOU - excesso de hóspedes aceite';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN06%' THEN RAISE NOTICE 'T08 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T08 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- T09: 2 hóspedes num quarto duplo (capacidade 2) -> ACEITE
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-08-10', '2030-08-12');
    PERFORM pg_temp.liga(a, 202, 2);
    RAISE NOTICE 'T09 OK - aceite (hóspedes = capacidade)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T09 FALHOU - foi rejeitado: %', SQLERRM;
END $$;


-- ============================== RN10 ==============================

-- T10: check-in numa reserva confirmada -> ACEITE
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-09-10', '2030-09-12', 'confirmada');
    PERFORM pg_temp.liga(a, 201);
    UPDATE reserva_quarto SET data_checkin_real = '2030-09-10 15:00'
     WHERE id_reserva = a AND numero_quarto = 201;
    RAISE NOTICE 'T10 OK - check-in aceite (reserva confirmada)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T10 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- T11: check-in numa reserva cancelada -> REJEITADO
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-09-20', '2030-09-22', 'cancelada');
    PERFORM pg_temp.liga(a, 201);
    UPDATE reserva_quarto SET data_checkin_real = '2030-09-20 15:00'
     WHERE id_reserva = a AND numero_quarto = 201;
    RAISE NOTICE 'T11 FALHOU - check-in aceite numa reserva cancelada';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN10%' THEN RAISE NOTICE 'T11 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T11 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- T12: check-in do 2º quarto de uma reserva já 'em_curso' -> ACEITE
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-10-10', '2030-10-12', 'em_curso');
    PERFORM pg_temp.liga(a, 201);
    PERFORM pg_temp.liga(a, 202);
    UPDATE reserva_quarto SET data_checkin_real = '2030-10-10 15:00'
     WHERE id_reserva = a AND numero_quarto = 201;
    UPDATE reserva_quarto SET data_checkin_real = '2030-10-10 15:30'
     WHERE id_reserva = a AND numero_quarto = 202;
    RAISE NOTICE 'T12 OK - check-in aceite no 2º quarto (reserva em_curso)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T12 FALHOU - foi rejeitado: %', SQLERRM;
END $$;


-- ============================== RN11 ==============================

-- T13: cancelar uma reserva que já tem check-in -> REJEITADO
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-11-10', '2030-11-12', 'confirmada');
    PERFORM pg_temp.liga(a, 201);
    UPDATE reserva_quarto SET data_checkin_real = '2030-11-10 15:00'
     WHERE id_reserva = a AND numero_quarto = 201;
    UPDATE reserva SET estado = 'cancelada' WHERE id_reserva = a;
    RAISE NOTICE 'T13 FALHOU - cancelamento aceite apesar do check-in';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'RN11%' THEN RAISE NOTICE 'T13 OK - rejeitado: %', SQLERRM;
    ELSE RAISE NOTICE 'T13 FALHOU - erro inesperado: %', SQLERRM; END IF;
END $$;

-- T14: cancelar uma reserva sem check-in -> ACEITE
DO $$
DECLARE a INTEGER;
BEGIN
    a := pg_temp.nova_reserva('2030-11-20', '2030-11-22', 'confirmada');
    PERFORM pg_temp.liga(a, 201);
    UPDATE reserva SET estado = 'cancelada' WHERE id_reserva = a;
    RAISE NOTICE 'T14 OK - cancelamento aceite (sem check-in)';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'T14 FALHOU - foi rejeitado: %', SQLERRM;
END $$;

-- Desfaz tudo: nenhum dado de teste fica na base de dados.
ROLLBACK;