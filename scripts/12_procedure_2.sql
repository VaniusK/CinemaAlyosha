
CREATE OR REPLACE PROCEDURE adjust_schedule(
    p_days INT DEFAULT 7,
    p_low_occupancy NUMERIC DEFAULT 0.35,
    p_high_occupancy NUMERIC DEFAULT 0.8
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_session RECORD;
    v_slot RECORD;
    v_movie RECORD;
    v_hall_id INT;
    v_removed INT;
    v_moved INT := 0;
    v_added INT := 0;
BEGIN
    IF p_days IS NULL OR p_days < 1 OR p_days > 30
       OR p_low_occupancy IS NULL OR p_high_occupancy IS NULL
       OR p_low_occupancy < 0 OR p_high_occupancy > 1
       OR p_low_occupancy >= p_high_occupancy THEN
        RAISE EXCEPTION 'Некорректный период или пороги заполняемости';
    END IF;

    LOCK TABLE sessions, tickets IN SHARE ROW EXCLUSIVE MODE;

    DELETE FROM sessions s
    USING v_movie_weekly_stats ws
    WHERE s.movie_id = ws.movie_id
      AND ws.avg_occupancy < p_low_occupancy
      AND s.start_time > CURRENT_TIMESTAMP
      AND s.start_time < CURRENT_DATE + p_days + 1
      AND NOT EXISTS (SELECT 1 FROM tickets t WHERE t.session_id = s.session_id);

    GET DIAGNOSTICS v_removed = ROW_COUNT;

    FOR v_session IN
        SELECT
            s.session_id,
            s.hall_id,
            s.start_time,
            m.duration_minutes,
            GREATEST(1, CEIL(ws.avg_tickets * CASE
                WHEN ws.avg_occupancy >= p_high_occupancy THEN 1.15
                ELSE 1
            END)) AS expected_viewers
        FROM sessions s
        JOIN movies m ON m.movie_id = s.movie_id
        JOIN v_movie_weekly_stats ws ON ws.movie_id = s.movie_id
        WHERE s.start_time > CURRENT_TIMESTAMP
          AND s.start_time < CURRENT_DATE + p_days + 1
          AND NOT EXISTS (SELECT 1 FROM tickets t WHERE t.session_id = s.session_id)
        ORDER BY s.start_time, expected_viewers DESC, s.session_id
    LOOP
        SELECT h.hall_id
        INTO v_hall_id
        FROM halls h
        WHERE NOT EXISTS (
            SELECT 1
            FROM sessions other_s
            JOIN movies other_m ON other_m.movie_id = other_s.movie_id
            WHERE other_s.hall_id = h.hall_id
              AND other_s.session_id <> v_session.session_id
              AND other_s.start_time < v_session.start_time
                    + (v_session.duration_minutes + 15) * INTERVAL '1 minute'
              AND other_s.start_time + (other_m.duration_minutes + 15) * INTERVAL '1 minute'
                    > v_session.start_time
        )
        ORDER BY
            GREATEST(v_session.expected_viewers - h.total_seats, 0),
            ABS(h.total_seats - v_session.expected_viewers),
            (h.hall_id <> v_session.hall_id),
            h.hall_id
        LIMIT 1;

        IF v_hall_id IS NOT NULL AND v_hall_id <> v_session.hall_id THEN
            UPDATE sessions
            SET hall_id = v_hall_id
            WHERE session_id = v_session.session_id;

            v_moved := v_moved + 1;
        END IF;
    END LOOP;

    FOR v_slot IN
        SELECT
            h.hall_id,
            h.total_seats,
            CURRENT_DATE + n + t.start_hour AS start_time,
            t.base_price
        FROM GENERATE_SERIES(0, p_days) AS g(n)
        CROSS JOIN halls h
        CROSS JOIN (
            VALUES (TIME '10:00', 250), (TIME '13:30', 350),
                   (TIME '17:00', 450), (TIME '20:30', 550)
        ) AS t(start_hour, base_price)
        WHERE CURRENT_DATE + n + t.start_hour > CURRENT_TIMESTAMP
        ORDER BY start_time, h.total_seats DESC, h.hall_id
    LOOP
        SELECT m.movie_id
        INTO v_movie
        FROM movies m
        JOIN v_movie_weekly_stats ws ON ws.movie_id = m.movie_id
        WHERE ws.avg_occupancy >= p_high_occupancy
          AND m.duration_minutes <= 195
          AND v_slot.start_time::DATE >= m.premiere_date
          AND (m.end_date IS NULL OR v_slot.start_time::DATE <= m.end_date)
          AND NOT EXISTS (
              SELECT 1
              FROM sessions s
              JOIN movies sm ON sm.movie_id = s.movie_id
              WHERE s.hall_id = v_slot.hall_id
                AND s.start_time < v_slot.start_time
                    + (m.duration_minutes + 15) * INTERVAL '1 minute'
                AND s.start_time + (sm.duration_minutes + 15) * INTERVAL '1 minute'
                    > v_slot.start_time
          )
          AND NOT EXISTS (
              SELECT 1
              FROM sessions s
              WHERE s.movie_id = m.movie_id
                AND s.start_time = v_slot.start_time
          )
        ORDER BY
            LEAST(v_slot.total_seats, ws.avg_tickets * 1.15) DESC,
            ws.avg_occupancy DESC,
            m.movie_id
        LIMIT 1;

        IF FOUND THEN
            INSERT INTO sessions (movie_id, hall_id, start_time, base_price)
            VALUES (v_movie.movie_id, v_slot.hall_id, v_slot.start_time, v_slot.base_price);

            v_added := v_added + 1;
        END IF;
    END LOOP;

    RAISE NOTICE 'Удалено сеансов: %, перенесено: %, добавлено: %',
        v_removed, v_moved, v_added;
END;
$$;
