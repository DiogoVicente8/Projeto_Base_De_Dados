-- =====================================================================
-- Fase 3 (7.6) - Versão do trigger RN03 SEM bloqueio (só para a experiência)
--
-- Substitui a função fn_rn03_sobreposicao por uma cópia igual, mas SEM a
-- linha "PERFORM 1 FROM quarto ... FOR UPDATE". Serve para mostrar que,
-- sem o bloqueio, duas sessões em simultâneo furam a regra RN03.
--
-- Depois da experiência, repor tudo com:  psql ... -f sql/run_all.sql
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_rn03_sobreposicao() RETURNS trigger AS $$
DECLARE
    r reserva%ROWTYPE;
BEGIN
    SELECT * INTO r FROM reserva WHERE id_reserva = NEW.id_reserva;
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