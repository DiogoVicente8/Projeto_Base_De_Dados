-- =====================================================================
-- Fase 3 (7.2) - Roles, vistas do auditor e privilégios
--
-- Ideia: em vez de dar permissões a pessoas, criam-se "papéis" (roles)
-- com as permissões de cada função no hotel. Depois, a cada pessoa
-- bastaria dizer "és rececionista" (GRANT rececionista TO ana).
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Criar as roles
-- NOLOGIN = servem só de grupo de permissões (ninguém se liga com elas,
-- e assim não há palavras-passe guardadas no repositório).
-- Só são criadas se ainda não existirem: as roles são globais ao
-- servidor PostgreSQL e podem já existir por outra base de dados.
-- ---------------------------------------------------------------------
DO $$
DECLARE r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY['rececionista', 'gestor', 'auditor'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', r);
        END IF;
    END LOOP;
END $$;


-- ---------------------------------------------------------------------
-- 2. Vistas do auditor
-- O auditor vê valores e datas para conferir receitas, mas NÃO vê
-- email nem telefone dos clientes. Uma vista corre com as permissões
-- do seu dono, por isso o auditor não precisa de acesso às tabelas.
-- ---------------------------------------------------------------------
CREATE VIEW v_auditor_reserva AS
SELECT vt.id_reserva,
       vt.id_cliente,
       c.nome AS nome_cliente,          -- só o nome, sem contactos
       vt.estado,
       vt.data_entrada_prev,
       vt.data_saida_prev,
       vt.noites,
       vt.total_alojamento,
       vt.total_consumos,
       vt.total,
       vt.total_pago,
       vt.saldo
FROM v_reserva_total vt
JOIN cliente c ON c.id_cliente = vt.id_cliente;

CREATE VIEW v_auditor_consumo AS
SELECT co.id_reserva,
       co.n_seq,
       co.data_hora,
       s.nome AS servico,
       co.quantidade,
       co.preco_unitario,
       co.quantidade * co.preco_unitario AS valor
FROM consumo co
JOIN servico s ON s.id_servico = co.id_servico;

CREATE VIEW v_auditor_pagamento AS
SELECT id_pagamento,
       id_reserva,
       data_hora,
       valor,
       metodo
FROM pagamento;


-- ---------------------------------------------------------------------
-- 3. Privilégios (GRANT)
-- ---------------------------------------------------------------------

-- RECECIONISTA: atende clientes e gere reservas, consumos e pagamentos.
-- Não altera preços, serviços nem funcionários.
GRANT SELECT ON tipo_quarto, quarto, cliente, funcionario, servico,
                reserva, reserva_quarto, consumo, pagamento,
                v_reserva_total
      TO rececionista;
GRANT INSERT, UPDATE ON cliente, reserva, reserva_quarto TO rececionista;
-- Consumos e pagamentos só se REGISTAM; não se alteram depois.
GRANT INSERT ON consumo, pagamento TO rececionista;

-- GESTOR: vê tudo e gere o catálogo (quartos, tipos/preços, serviços,
-- funcionários). Não mexe em reservas, consumos nem pagamentos.
GRANT SELECT ON tipo_quarto, quarto, cliente, funcionario, servico,
                reserva, reserva_quarto, consumo, pagamento,
                v_reserva_total
      TO gestor;
GRANT INSERT, UPDATE ON quarto, tipo_quarto, servico, funcionario TO gestor;

-- AUDITOR: só lê as vistas de auditoria. Nada de escritas, nada de
-- acesso às tabelas (por isso não vê email nem telefone).
GRANT SELECT ON v_auditor_reserva, v_auditor_consumo, v_auditor_pagamento
      TO auditor;