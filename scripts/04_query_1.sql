WITH session_occupancy AS (
    SELECT
        s.hall_id,
        (COUNT(t.ticket_id)::NUMERIC / h.total_seats) * 100 AS occupancy_pct
    FROM sessions s
    JOIN halls h ON h.hall_id = s.hall_id
    LEFT JOIN tickets t ON t.session_id = s.session_id
    WHERE s.start_time >= CURRENT_TIMESTAMP - INTERVAL '7 days'
      AND s.start_time <= CURRENT_TIMESTAMP
    GROUP BY s.session_id, s.hall_id, h.total_seats
)
SELECT
    h.hall_number,
    ROUND(AVG(so.occupancy_pct), 2) AS avg_occupancy_pct
FROM session_occupancy so
JOIN halls h ON h.hall_id = so.hall_id
GROUP BY h.hall_id, h.hall_number
HAVING AVG(so.occupancy_pct) > 90
ORDER BY avg_occupancy_pct DESC;