SELECT
    h.hall_number,
    t.row_number,
    t.seat_number,
    COUNT(*) AS bookings_count
FROM tickets t
JOIN sessions s ON s.session_id = t.session_id
JOIN halls h ON h.hall_id = s.hall_id
GROUP BY h.hall_id, h.hall_number, t.row_number, t.seat_number
ORDER BY bookings_count DESC, h.hall_number ASC, t.row_number ASC, t.seat_number ASC
LIMIT 10;