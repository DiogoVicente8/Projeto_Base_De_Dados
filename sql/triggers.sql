-- RN03: impede períodos sobrepostos para o mesmo quarto.
-- O bloqueio da linha do quarto serializa verificações concorrentes.
CREATE OR REPLACE FUNCTION fn_rn03_sobreposicao() RETURNS trigger AS $$
DECLARE
    r reserva%ROWTYPE;
BEGIN
    PERFORM 1 FROM quarto WHERE numero = NEW.numero_quarto FOR UPDATE;
    SELECT *INTO r FROM reserva WHERE id_reserva = NEW.id_reserva;
    IF r.estado <> 'cancelada' AND EXISTS (
        SELECT 1
          FROM reserva_quarto rq
          JOIN reserva o ON o.id_reserva = rq.id_reserva
         WHERE rq.numero_quarto = NEW.numero_quarto
           AND rq.id_reserva <> NEW.id_reserva
           AND o.estado <> 'cancelada'
           AND o.data_entrada_prev < r.data_saida_prev
           AND o.data_saida_prev > r.data_entrada_prev
    ) THEN
        RAISE EXCEPTION 'RN03: quarto % já reservado nesse período', NEW.numero_quarto;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public;

CREATE TRIGGER trg_rn03_rq
BEFORE INSERT OR UPDATE OF id_reserva, numero_quarto ON reserva_quarto
FOR EACH ROW EXECUTE FUNCTION fn_rn03_sobreposicao();

-- RN03 (segundo trigger): voltar a verificar quando mudam as datas
-- ou o estado da reserva. Percorrer todos os quartos associados.
CREATE OR REPLACE FUNCTION fn_rn03_sobreposicao_reserva() RETURNS trigger AS $$
DECLARE
    v_quarto INTEGER;
BEGIN
       -- Uma reserva cancelada não ocupa quartos no calendário.
    IF NEW.estado = 'cancelada' THEN RETURN NEW; END IF;

    -- Bloqueia os quartos por ordem para evitar conflitos concorrentes.
    FOR v_quarto IN
        SELECT rq.numero_quarto FROM reserva_quarto rq
         WHERE rq.id_reserva = NEW.id_reserva ORDER BY rq.numero_quarto
    LOOP
        PERFORM 1 FROM quarto q WHERE q.numero = v_quarto FOR UPDATE;
        IF EXISTS (
            SELECT 1 FROM reserva_quarto outra_rq
              JOIN reserva outra ON outra.id_reserva = outra_rq.id_reserva
             WHERE outra_rq.numero_quarto = v_quarto
               AND outra_rq.id_reserva <> NEW.id_reserva
               AND outra.estado <> 'cancelada'
               AND outra.data_entrada_prev < NEW.data_saida_prev
               AND outra.data_saida_prev > NEW.data_entrada_prev
        ) THEN
            RAISE EXCEPTION
                'RN03: quarto % já reservado nesse período', v_quarto;
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public;

CREATE TRIGGER trg_rn03_reserva
BEFORE UPDATE OF data_entrada_prev, data_saida_prev, estado ON reserva
FOR EACH ROW EXECUTE FUNCTION fn_rn03_sobreposicao_reserva();

-- RN04: impedir associação a quarto em manutenção.
CREATE OR REPLACE FUNCTION fn_rn04_quarto_manutencao()
RETURNS trigger AS $$
DECLARE
    estado_quarto VARCHAR(20);
BEGIN
    SELECT q.estado
      INTO estado_quarto
      FROM quarto q
     WHERE q.numero = NEW.numero_quarto;

    IF estado_quarto = 'manutencao' THEN
        RAISE EXCEPTION 'RN04: quarto % está em manutenção', NEW.numero_quarto;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_rn04_reserva_quarto
BEFORE INSERT OR UPDATE OF numero_quarto ON reserva_quarto
FOR EACH ROW EXECUTE FUNCTION fn_rn04_quarto_manutencao();

-- RN06: validar número de hóspedes contra a capacidade do tipo de quarto.
CREATE OR REPLACE FUNCTION fn_rn06_capacidade()
RETURNS trigger AS $$
DECLARE
    capacidade_quarto INTEGER;
BEGIN
    SELECT t.capacidade_max
      INTO capacidade_quarto
      FROM quarto q
      JOIN tipo_quarto t ON t.id_tipo = q.id_tipo
     WHERE q.numero = NEW.numero_quarto;

    IF NEW.n_hospedes > capacidade_quarto THEN
        RAISE EXCEPTION 'RN06: número de hóspedes excede a capacidade do quarto %', NEW.numero_quarto;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_rn06_reserva_quarto
BEFORE INSERT OR UPDATE OF n_hospedes, numero_quarto ON reserva_quarto
FOR EACH ROW EXECUTE FUNCTION fn_rn06_capacidade();

-- RN10: validar o estado da reserva ao registar ou alterar o check-in.
CREATE OR REPLACE FUNCTION fn_rn10_checkin_estado()
RETURNS trigger AS $$
DECLARE
    estado_reserva VARCHAR(20);
BEGIN
    SELECT r.estado
      INTO estado_reserva
      FROM reserva r
     WHERE r.id_reserva = NEW.id_reserva;

    IF NEW.data_checkin_real IS NOT NULL
       AND (TG_OP = 'INSERT'
            OR OLD.data_checkin_real IS DISTINCT FROM NEW.data_checkin_real)
       AND estado_reserva NOT IN ('confirmada', 'em_curso') THEN
        RAISE EXCEPTION
            'RN10: não é possível registar check-in para a reserva % no estado %',
            NEW.id_reserva, estado_reserva;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_rn10_reserva_quarto
BEFORE INSERT OR UPDATE OF data_checkin_real ON reserva_quarto
FOR EACH ROW EXECUTE FUNCTION fn_rn10_checkin_estado();

-- RN11: impedir o cancelamento de reserva que já tenha check-in real.
CREATE OR REPLACE FUNCTION fn_rn11_cancelamento_com_checkin()
RETURNS trigger AS $$
BEGIN
    IF NEW.estado = 'cancelada'
       AND OLD.estado IS DISTINCT FROM NEW.estado
       AND EXISTS (
           SELECT 1
             FROM reserva_quarto rq
            WHERE rq.id_reserva = NEW.id_reserva
              AND rq.data_checkin_real IS NOT NULL
       ) THEN
        RAISE EXCEPTION
            'RN11: não é possível cancelar a reserva % que já tem check-in real',
            NEW.id_reserva;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_rn11_reserva
BEFORE UPDATE OF estado ON reserva
FOR EACH ROW EXECUTE FUNCTION fn_rn11_cancelamento_com_checkin();
