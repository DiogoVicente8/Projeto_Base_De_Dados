-- Triggers das vendas (João): consumos e pagamentos.
-- Criados depois do povoamento (ver run_all.sql), como os do núcleo.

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
    IF NEW.n_seq IS NULL THEN
        SELECT COALESCE(MAX(n_seq), 0) + 1 INTO NEW.n_seq
          FROM consumo WHERE id_reserva = NEW.id_reserva;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public;

CREATE TRIGGER trg_consumo_validar
    BEFORE INSERT ON consumo
    FOR EACH ROW EXECUTE FUNCTION fn_consumo_validar();