CREATE OR REPLACE VIEW v_session_sales_week AS
SELECT
    s.session_id,
    s.movie_id,
    s.hall_id,
    s.start_time::TIME AS start_hour,
    h.total_seats,
    COUNT(t.ticket_id) AS tickets_sold,
    COUNT(t.ticket_id)::NUMERIC / h.total_seats AS occupancy
FROM sessions s
JOIN halls h ON h.hall_id = s.hall_id
JOIN movies m ON m.movie_id = s.movie_id
LEFT JOIN tickets t ON t.session_id = s.session_id
    AND t.status IN ('оплачен', 'использован')
WHERE s.start_time >= CURRENT_TIMESTAMP - INTERVAL '7 days'
  AND s.start_time + m.duration_minutes * INTERVAL '1 minute' <= CURRENT_TIMESTAMP
GROUP BY s.session_id, s.movie_id, s.hall_id, h.total_seats;

CREATE OR REPLACE VIEW v_movie_weekly_stats AS
SELECT
    movie_id,
    COUNT(*) AS sessions_count,
    SUM(tickets_sold) AS tickets_sold,
    AVG(tickets_sold) AS avg_tickets,
    AVG(occupancy) AS avg_occupancy
FROM v_session_sales_week
GROUP BY movie_id;

CREATE OR REPLACE VIEW v_optimal_schedule AS
WITH slots AS (
    SELECT
        CURRENT_DATE + n + t.start_hour AS start_time,
        t.start_hour,
        t.base_price
    FROM GENERATE_SERIES(1, 7) AS g(n)
    CROSS JOIN (
        VALUES (TIME '10:00', 250), (TIME '13:30', 350),
               (TIME '17:00', 450), (TIME '20:30', 550)
    ) AS t(start_hour, base_price)
), hourly_stats AS (
    SELECT
        movie_id,
        start_hour,
        AVG(tickets_sold) AS avg_tickets,
        AVG(occupancy) AS avg_occupancy
    FROM v_session_sales_week
    GROUP BY movie_id, start_hour
), hall_stats AS (
    SELECT hall_id, AVG(occupancy) AS avg_occupancy
    FROM v_session_sales_week
    GROUP BY hall_id
), demand AS (
    SELECT
        sl.start_time,
        sl.base_price,
        m.movie_id,
        m.title,
        COALESCE(hs.avg_tickets, ws.avg_tickets, 0) *
            CASE
                WHEN COALESCE(hs.avg_occupancy, ws.avg_occupancy, 0) >= 0.8 THEN 1.15
                ELSE 1
            END AS expected_demand,
        COALESCE(hs.avg_occupancy, ws.avg_occupancy, 0) AS historical_occupancy
    FROM slots sl
    JOIN movies m ON sl.start_time::DATE >= m.premiere_date
        AND (m.end_date IS NULL OR sl.start_time::DATE <= m.end_date)
        AND m.duration_minutes <= 195
    LEFT JOIN v_movie_weekly_stats ws ON ws.movie_id = m.movie_id
    LEFT JOIN hourly_stats hs ON hs.movie_id = m.movie_id
        AND hs.start_hour = sl.start_hour
), ranked_movies AS (
    SELECT
        d.*,
        ROW_NUMBER() OVER (
            PARTITION BY start_time
            ORDER BY expected_demand DESC, historical_occupancy DESC, movie_id
        ) AS rn
    FROM demand d
), ranked_halls AS (
    SELECT
        h.*,
        ROW_NUMBER() OVER (
            ORDER BY h.total_seats DESC, hs.avg_occupancy DESC NULLS LAST, h.hall_id
        ) AS rn
    FROM halls h
    LEFT JOIN hall_stats hs ON hs.hall_id = h.hall_id
)
SELECT
    rm.start_time,
    rm.movie_id,
    rm.title,
    rh.hall_id,
    rh.hall_number,
    rh.total_seats,
    rm.base_price,
    ROUND(rm.historical_occupancy * 100, 2) AS historical_occupancy_pct,
    LEAST(rh.total_seats, ROUND(rm.expected_demand)::INT) AS expected_viewers,
    ROUND(LEAST(rh.total_seats, ROUND(rm.expected_demand)::INT)::NUMERIC
        / rh.total_seats * 100, 2) AS expected_occupancy_pct,
    LEAST(rh.total_seats, ROUND(rm.expected_demand)::INT) * rm.base_price AS expected_revenue
FROM ranked_movies rm
JOIN ranked_halls rh ON rh.rn = rm.rn
ORDER BY rm.start_time, rh.hall_number;
