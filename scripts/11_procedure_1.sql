CREATE OR REPLACE PROCEDURE check_ticket_sale(
    p_session_id INT,
    p_viewer_id INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total_seats INT;
    v_age_rating INT;
    v_start_time TIMESTAMP;
    v_birth_date DATE;
    v_viewer_age INT;
BEGIN
    SELECT h.total_seats, m.age_rating, s.start_time
    INTO v_total_seats, v_age_rating, v_start_time
    FROM sessions s
    JOIN halls h ON h.hall_id = s.hall_id
    JOIN movies m ON m.movie_id = s.movie_id
    WHERE s.session_id = p_session_id;

    IF NOT FOUND THEN
        RAISE NOTICE 'Нельзя продать: сеанс не найден';
        RETURN;
    END IF;

    IF v_start_time <= CURRENT_TIMESTAMP THEN
        RAISE NOTICE 'Нельзя продать: сеанс уже начался';
        RETURN;
    END IF;

    IF (SELECT COUNT(*) FROM tickets WHERE session_id = p_session_id) >= v_total_seats THEN
        RAISE NOTICE 'Нельзя продать: нет свободных мест';
        RETURN;
    END IF;

    SELECT birth_date
    INTO v_birth_date
    FROM viewers
    WHERE viewer_id = p_viewer_id;

    IF NOT FOUND THEN
        RAISE NOTICE 'Нельзя продать: зритель не найден';
        RETURN;
    END IF;

    v_viewer_age := EXTRACT(YEAR FROM AGE(v_start_time::DATE, v_birth_date));

    IF v_viewer_age < v_age_rating THEN
        RAISE NOTICE 'Нельзя продать: возраст зрителя (% лет) ниже рейтинга фильма (%+)',
            v_viewer_age, v_age_rating;
        RETURN;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM tickets
        WHERE session_id = p_session_id
          AND viewer_id = p_viewer_id
          AND status = 'забронирован'
    ) THEN
        RAISE NOTICE 'Нельзя продать: у зрителя уже есть активное бронирование';
        RETURN;
    END IF;

    RAISE NOTICE 'Можно продать';
END;
$$;
