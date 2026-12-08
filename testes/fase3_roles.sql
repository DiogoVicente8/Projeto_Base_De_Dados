-- =====================================================================
-- Fase 3 (7.2) - Testes das roles
--
-- Como correr (com a base criada pelo run_all.sql, como utilizador
-- administrador, por exemplo postgres):
--   psql -U postgres -d Alojamento -f testes/fase3_roles.sql
--
-- SET LOCAL ROLE x  -> passa a agir "como se fosse" a role x
-- RESET ROLE        -> volta a ser o administrador
-- Tudo termina em ROLLBACK: nada fica gravado.
-- =====================================================================

BEGIN;
-- ======================== RECECIONISTA ========================

-- R01: faz uma reserva completa (reserva + quarto) -> PERMITIDO
-- (também confirma que os triggers funcionam para esta role)
DO $$
DECLARE a INTEGER;
BEGIN
    SET LOCAL ROLE rececionista;
    INSERT INTO reserva (data_entrada_prev, data_saida_prev, id_cliente, id_funcionario)
    VALUES ('2031-01-10', '2031-01-12',
            (SELECT MIN(id_cliente) FROM cliente),
            (SELECT MIN(id_funcionario) FROM funcionario))
    RETURNING id_reserva INTO a;
    INSERT INTO reserva_quarto (id_reserva, numero_quarto, preco_noite, n_hospedes)
    VALUES (a, 201, 50, 1);
    RAISE NOTICE 'R01 OK - rececionista criou a reserva';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'R01 FALHOU - %', SQLERRM;
END $$;
RESET ROLE;

-- R02: altera o preço de um tipo de quarto -> NEGADO
DO $$
BEGIN
    SET LOCAL ROLE rececionista;
    UPDATE tipo_quarto SET preco_base_noite = 1;
    RAISE NOTICE 'R02 FALHOU - a alteração foi aceite';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'R02 OK - negado: %', SQLERRM;
WHEN OTHERS THEN
    RAISE NOTICE 'R02 FALHOU - erro inesperado: %', SQLERRM;
END $$;
RESET ROLE;

-- R03: apaga reservas -> NEGADO (o histórico mantém-se, RD14)
DO $$
BEGIN
    SET LOCAL ROLE rececionista;
    DELETE FROM reserva;
    RAISE NOTICE 'R03 FALHOU - o DELETE foi aceite';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'R03 OK - negado: %', SQLERRM;
WHEN OTHERS THEN
    RAISE NOTICE 'R03 FALHOU - erro inesperado: %', SQLERRM;
END $$;
RESET ROLE;

-- R04: altera um pagamento já registado -> NEGADO
DO $$
BEGIN
    SET LOCAL ROLE rececionista;
    UPDATE pagamento SET valor = 1;
    RAISE NOTICE 'R04 FALHOU - a alteração foi aceite';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'R04 OK - negado: %', SQLERRM;
WHEN OTHERS THEN
    RAISE NOTICE 'R04 FALHOU - erro inesperado: %', SQLERRM;
END $$;
RESET ROLE;

-- ============================ GESTOR ============================

-- R05: altera o preço de um serviço -> PERMITIDO
DO $$
BEGIN
    SET LOCAL ROLE gestor;
    UPDATE servico SET preco_unitario = preco_unitario WHERE id_servico = 1;
    RAISE NOTICE 'R05 OK - gestor alterou o serviço';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'R05 FALHOU - %', SQLERRM;
END $$;
RESET ROLE;

-- R06: apaga pagamentos -> NEGADO
DO $$
BEGIN
    SET LOCAL ROLE gestor;
    DELETE FROM pagamento;
    RAISE NOTICE 'R06 FALHOU - o DELETE foi aceite';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'R06 OK - negado: %', SQLERRM;
WHEN OTHERS THEN
    RAISE NOTICE 'R06 FALHOU - erro inesperado: %', SQLERRM;
END $$;
RESET ROLE;

-- ============================ AUDITOR ============================

-- R07: lê a vista de reservas -> PERMITIDO
DO $$
DECLARE n INTEGER;
BEGIN
    SET LOCAL ROLE auditor;
    SELECT COUNT(*) INTO n FROM v_auditor_reserva;
    RAISE NOTICE 'R07 OK - auditor leu a vista (% reservas)', n;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'R07 FALHOU - %', SQLERRM;
END $$;
RESET ROLE;

-- R08: lê o email dos clientes -> NEGADO
DO $$
BEGIN
    SET LOCAL ROLE auditor;
    PERFORM email FROM cliente;
    RAISE NOTICE 'R08 FALHOU - o auditor leu a tabela cliente';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'R08 OK - negado: %', SQLERRM;
WHEN OTHERS THEN
    RAISE NOTICE 'R08 FALHOU - erro inesperado: %', SQLERRM;
END $$;
RESET ROLE;

-- R09: a vista do auditor não expõe email nem telefone
DO $$
DECLARE n INTEGER;
BEGIN
    SELECT COUNT(*) INTO n
    FROM information_schema.columns
    WHERE table_name LIKE 'v\_auditor%'
      AND column_name IN ('email', 'telefone');
    IF n = 0 THEN RAISE NOTICE 'R09 OK - as vistas do auditor não têm email nem telefone';
    ELSE RAISE NOTICE 'R09 FALHOU - % coluna(s) de contactos expostas', n; END IF;
END $$;

-- R10: tenta registar um pagamento -> NEGADO
DO $$
BEGIN
    SET LOCAL ROLE auditor;
    INSERT INTO pagamento (valor, metodo, id_reserva) VALUES (1, 'cartao', 1);
    RAISE NOTICE 'R10 FALHOU - o auditor conseguiu escrever';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'R10 OK - negado: %', SQLERRM;
WHEN OTHERS THEN
    RAISE NOTICE 'R10 FALHOU - erro inesperado: %', SQLERRM;
END $$;
RESET ROLE;

ROLLBACK;