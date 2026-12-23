-- Triggers das vendas (consumos e pagamentos).
-- Criados depois do povoamento (ver run_all.sql).

-- RN11/RN12: só há consumos em reservas em curso e de serviços ativos.
-- RN13: sem preço indicado, usa o preço atual do serviço.
-- n_seq: sem número indicado, usa o seguinte dentro da reserva.
-- O FOR UPDATE na reserva evita dois consumos com o mesmo n_seq
-- quando são registados ao mesmo tempo.
CREATE OR REPLACE FUNCTION fn_consumo_validar() RETURNS trigger AS $$
DECLARE
    v_estado VARCHAR;
    v_ativo  BOOLEAN;
    v_preco  NUMERIC(10,2);
BEGIN
    SELECT estado INTO v_estado
      FROM reserva WHERE id_reserva = NEW.id_reserva
       FOR UPDATE;
    IF NOT FOUND THEN
        RETURN NEW;   -- reserva inexistente: a FK dá o erro
    END IF;
    IF v_estado <> 'em_curso' THEN
        RAISE EXCEPTION 'RN12: só se registam consumos em reservas em curso (a reserva % está %)',
            NEW.id_reserva, v_estado;
    END IF;

    -- n_seq calculado antes de verificar o serviço: se o serviço não
    -- existir, o erro certo é o da FK, e não "n_seq nulo".
    IF NEW.n_seq IS NULL THEN
        SELECT COALESCE(MAX(n_seq), 0) + 1 INTO NEW.n_seq
          FROM consumo WHERE id_reserva = NEW.id_reserva;
    END IF;

    SELECT ativo, preco_unitario INTO v_ativo, v_preco
      FROM servico WHERE id_servico = NEW.id_servico;
    IF NOT FOUND THEN
        RETURN NEW;   -- serviço inexistente: a FK dá o erro
    END IF;
    IF NOT v_ativo THEN
        RAISE EXCEPTION 'RN12: o serviço % está inativo', NEW.id_servico;
    END IF;

    IF NEW.preco_unitario IS NULL THEN
        NEW.preco_unitario := v_preco;                       -- RN13
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public;

CREATE TRIGGER trg_consumo_validar
    BEFORE INSERT ON consumo
    FOR EACH ROW EXECUTE FUNCTION fn_consumo_validar();


-- RN14: a data do pagamento não pode estar no futuro.
-- RN15: o total pago não pode ultrapassar o total da reserva.
-- FOR UPDATE: bloqueia a reserva para dois pagamentos simultâneos
-- não passarem os dois a verificação com o mesmo saldo.
CREATE OR REPLACE FUNCTION fn_pagamento_validar() RETURNS trigger AS $$
DECLARE
    v_total NUMERIC(10,2);
    v_pago  NUMERIC(10,2);
BEGIN
    IF NEW.data_hora > LOCALTIMESTAMP THEN
        RAISE EXCEPTION 'RN14: a data do pagamento (%) não pode estar no futuro', NEW.data_hora;
    END IF;

    PERFORM 1 FROM reserva WHERE id_reserva = NEW.id_reserva FOR UPDATE;
    IF NOT FOUND THEN
        RETURN NEW;   -- reserva inexistente: a FK dá o erro
    END IF;

    SELECT total INTO v_total
      FROM v_reserva_total WHERE id_reserva = NEW.id_reserva;
    SELECT COALESCE(SUM(valor), 0) INTO v_pago
      FROM pagamento
     WHERE id_reserva = NEW.id_reserva
       AND id_pagamento <> NEW.id_pagamento;   -- num UPDATE, não conta o valor antigo

    IF v_pago + NEW.valor > v_total THEN
        RAISE EXCEPTION 'RN15: o total pago (%) ultrapassa o total da reserva % (%)',
            v_pago + NEW.valor, NEW.id_reserva, v_total;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public;

CREATE TRIGGER trg_pagamento_validar
    BEFORE INSERT OR UPDATE ON pagamento
    FOR EACH ROW EXECUTE FUNCTION fn_pagamento_validar();