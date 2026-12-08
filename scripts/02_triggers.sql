CREATE OR REPLACE FUNCTION fn_check_session_schedule()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_duration INT;
    v_premiere DATE;
    v_new_end TIMESTAMP;
    v_conflict_exists BOOLEAN;
BEGIN
    SELECT duration_minutes, premiere_date
    INTO v_duration, v_premiere
    FROM movies
    WHERE movie_id = NEW.movie_id;

    IF NEW.start_time::DATE < v_premiere THEN
        RAISE EXCEPTION 'Нельзя запланировать сеанс раньше даты премьеры (%)', v_premiere;
    END IF;

    v_new_end := NEW.start_time + (v_duration + 15) * INTERVAL '1 minute';

    SELECT EXISTS (
        SELECT 1
        FROM sessions s
        JOIN movies m ON m.movie_id = s.movie_id
        WHERE s.hall_id = NEW.hall_id
          AND s.session_id != COALESCE(NEW.session_id, -1)
          AND s.start_time < v_new_end
          AND (s.start_time + (m.duration_minutes + 15) * INTERVAL '1 minute') > NEW.start_time
    )
    INTO v_conflict_exists;

    IF v_conflict_exists THEN
        RAISE EXCEPTION 'Зал % занят в выбранное время (с учётом уборки 15 минут)', NEW.hall_id;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_check_session_schedule
BEFORE INSERT OR UPDATE ON sessions
FOR EACH ROW
EXECUTE FUNCTION fn_check_session_schedule();

CREATE OR REPLACE FUNCTION fn_validate_ticket_and_loyalty()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_total_seats INT;
    v_occupied_seats INT;
    v_base_price NUMERIC;
    v_ticket_price NUMERIC;
    v_age_rating INT;
    v_session_date DATE;
    v_birth_date DATE;
    v_viewer_age INT;
    v_current_points INT;
BEGIN
    SELECT h.total_seats, m.age_rating, s.start_time::DATE, s.base_price
    INTO v_total_seats, v_age_rating, v_session_date, v_base_price
    FROM sessions s
    JOIN halls h ON h.hall_id = s.hall_id
    JOIN movies m ON m.movie_id = s.movie_id
    WHERE s.session_id = NEW.session_id;

    SELECT COUNT(*)
    INTO v_occupied_seats
    FROM tickets
    WHERE session_id = NEW.session_id
      AND ticket_id <> COALESCE(NEW.ticket_id, -1);

    IF v_occupied_seats >= v_total_seats THEN
        RAISE EXCEPTION 'В зале больше нет свободных мест на этот сеанс';
    END IF;

    IF NEW.viewer_id IS NOT NULL THEN
        SELECT birth_date, loyalty_points
        INTO v_birth_date, v_current_points
        FROM viewers
        WHERE viewer_id = NEW.viewer_id;

        v_viewer_age := EXTRACT(YEAR FROM AGE(v_session_date, v_birth_date));
        IF v_viewer_age < v_age_rating THEN
            RAISE EXCEPTION 'Возраст зрителя (% лет) не соответствует возрастному рейтингу фильма (%+)', v_viewer_age, v_age_rating;
        END IF;
    ELSIF NEW.points_spent > 0 THEN
        RAISE EXCEPTION 'Для списания баллов лояльности необходимо указать зрителя';
    END IF;

    IF TG_OP = 'UPDATE' AND OLD.status <> 'забронирован' THEN
        IF NEW.status = 'забронирован'
           OR (OLD.status = 'использован' AND NEW.status <> 'использован') THEN
            RAISE EXCEPTION 'Нельзя вернуть билет из статуса «%» в статус «%»', OLD.status, NEW.status;
        END IF;

        IF NEW.session_id IS DISTINCT FROM OLD.session_id
           OR NEW.ticket_type IS DISTINCT FROM OLD.ticket_type
           OR NEW.points_spent IS DISTINCT FROM OLD.points_spent
           OR (OLD.points_spent > 0 AND NEW.viewer_id IS DISTINCT FROM OLD.viewer_id) THEN
            RAISE EXCEPTION 'Нельзя изменить условия покупки после оплаты билета';
        END IF;

        NEW.final_price := OLD.final_price;
        RETURN NEW;
    END IF;

    v_ticket_price := ROUND(v_base_price * CASE NEW.ticket_type
        WHEN 'детский' THEN 0.7
        WHEN 'льготный' THEN 0.8
        ELSE 1
    END, 2);

    IF NEW.points_spent > v_ticket_price THEN
        RAISE EXCEPTION 'Число баллов (%) превышает стоимость билета (%)', NEW.points_spent, v_ticket_price;
    END IF;

    IF NEW.status = 'забронирован' AND NEW.points_spent > v_current_points THEN
        RAISE EXCEPTION 'Недостаточно баллов лояльности: доступно %, требуется %', v_current_points, NEW.points_spent;
    END IF;

    NEW.final_price := v_ticket_price - NEW.points_spent;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_ticket_and_loyalty
BEFORE INSERT OR UPDATE ON tickets
FOR EACH ROW
EXECUTE FUNCTION fn_validate_ticket_and_loyalty();

CREATE OR REPLACE FUNCTION fn_update_ticket_loyalty()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_current_points INT;
    v_points_to_spend INT := 0;
    v_earned_points INT := 0;
BEGIN
    IF NEW.viewer_id IS NULL OR NEW.status = 'забронирован' THEN
        RETURN NULL;
    END IF;

    IF TG_OP = 'INSERT' OR OLD.status = 'забронирован' THEN
        v_points_to_spend := NEW.points_spent;
    END IF;

    IF NEW.status = 'использован' AND (TG_OP = 'INSERT' OR OLD.status <> 'использован') THEN
        v_earned_points := FLOOR(NEW.final_price / 10)::INT;
    END IF;

    IF v_points_to_spend > 0 THEN
        SELECT loyalty_points
        INTO v_current_points
        FROM viewers
        WHERE viewer_id = NEW.viewer_id
        FOR NO KEY UPDATE;

        IF v_current_points < v_points_to_spend THEN
            RAISE EXCEPTION 'Недостаточно баллов лояльности: доступно %, требуется %', v_current_points, v_points_to_spend;
        END IF;
    END IF;

    IF v_points_to_spend > 0 OR v_earned_points > 0 THEN
        UPDATE viewers
        SET loyalty_points = loyalty_points - v_points_to_spend + v_earned_points
        WHERE viewer_id = NEW.viewer_id;
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_update_ticket_loyalty
AFTER INSERT OR UPDATE ON tickets
FOR EACH ROW
EXECUTE FUNCTION fn_update_ticket_loyalty();

CREATE OR REPLACE FUNCTION fn_check_review_eligibility()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_watched BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1
        FROM tickets t
        JOIN sessions s ON s.session_id = t.session_id
        WHERE t.viewer_id = NEW.viewer_id
          AND s.movie_id = NEW.movie_id
          AND t.status = 'использован'
    )
    INTO v_watched;

    IF NOT v_watched THEN
        RAISE EXCEPTION 'Отзыв можно оставить только после просмотра фильма';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_check_review_eligibility
BEFORE INSERT ON reviews
FOR EACH ROW
EXECUTE FUNCTION fn_check_review_eligibility();

CREATE OR REPLACE FUNCTION fn_recalc_concession_order_total()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id INT;
BEGIN
    v_order_id := COALESCE(NEW.order_id, OLD.order_id);

    UPDATE concession_orders
    SET total_amount = COALESCE((
        SELECT SUM(quantity * unit_price)
        FROM concession_order_items
        WHERE order_id = v_order_id
    ), 0)
    WHERE order_id = v_order_id;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_recalc_concession_order_total
AFTER INSERT OR UPDATE OR DELETE ON concession_order_items
FOR EACH ROW
EXECUTE FUNCTION fn_recalc_concession_order_total();
