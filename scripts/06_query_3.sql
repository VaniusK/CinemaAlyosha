WITH daily_attendance AS (
    SELECT
        s.start_time::DATE AS visit_date,
        COUNT(t.ticket_id) AS visitors_count
    FROM sessions s
    LEFT JOIN tickets t ON t.session_id = s.session_id
        AND t.status = 'использован'
    WHERE s.start_time::DATE < CURRENT_DATE
    GROUP BY s.start_time::DATE
)
SELECT
    CASE EXTRACT(ISODOW FROM visit_date)::INT
        WHEN 1 THEN 'Понедельник'
        WHEN 2 THEN 'Вторник'
        WHEN 3 THEN 'Среда'
        WHEN 4 THEN 'Четверг'
        WHEN 5 THEN 'Пятница'
        WHEN 6 THEN 'Суббота'
        WHEN 7 THEN 'Воскресенье'
    END AS day_of_week,
    ROUND(AVG(visitors_count), 2) AS avg_visitors
FROM daily_attendance
GROUP BY EXTRACT(ISODOW FROM visit_date)
ORDER BY avg_visitors DESC;