CREATE OR REPLACE VIEW v_sales_dynamics AS
WITH categorized_sessions AS (
    SELECT
        s.session_id,
        s.base_price,
        EXTRACT(ISODOW FROM s.start_time)::INT AS dow_num,
        CASE EXTRACT(ISODOW FROM s.start_time)::INT
            WHEN 1 THEN 'Понедельник'
            WHEN 2 THEN 'Вторник'
            WHEN 3 THEN 'Среда'
            WHEN 4 THEN 'Четверг'
            WHEN 5 THEN 'Пятница'
            WHEN 6 THEN 'Суббота'
            WHEN 7 THEN 'Воскресенье'
        END AS day_of_week,
        CASE
            WHEN EXTRACT(HOUR FROM s.start_time) BETWEEN 6 AND 11 THEN 1
            WHEN EXTRACT(HOUR FROM s.start_time) BETWEEN 12 AND 17 THEN 2
            WHEN EXTRACT(HOUR FROM s.start_time) BETWEEN 18 AND 23 THEN 3
            ELSE 4
        END AS time_order,
        CASE
            WHEN EXTRACT(HOUR FROM s.start_time) BETWEEN 6 AND 11 THEN 'утро'
            WHEN EXTRACT(HOUR FROM s.start_time) BETWEEN 12 AND 17 THEN 'день'
            WHEN EXTRACT(HOUR FROM s.start_time) BETWEEN 18 AND 23 THEN 'вечер'
            ELSE 'ночь'
        END AS time_of_day
    FROM sessions s
)
SELECT
    cs.day_of_week,
    cs.time_of_day,
    COUNT(t.ticket_id) AS tickets_sold,
    ROUND(AVG(cs.base_price), 2) AS avg_base_price,
    ROUND(AVG(t.final_price), 2) AS avg_final_price,
    MIN(t.final_price) AS min_final_price,
    MAX(t.final_price) AS max_final_price
FROM categorized_sessions cs
LEFT JOIN tickets t ON t.session_id = cs.session_id
    AND t.status IN ('оплачен', 'использован')
GROUP BY cs.dow_num, cs.day_of_week, cs.time_order, cs.time_of_day
ORDER BY cs.dow_num, cs.time_order;