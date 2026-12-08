-- Залы
INSERT INTO halls (hall_number, total_seats, screen_type, sound_system)
VALUES
    (101, 60, 'обычный', 'Dolby Digital'),
    (102, 100, 'IMAX', 'Dolby Atmos'),
    (201, 55, 'обычный', 'Dolby Digital'),
    (202, 80, '4DX', 'Dolby Stereo');

-- Фильмы
INSERT INTO movies (title, genre, duration_minutes, age_rating, premiere_date)
VALUES
    ('Алеша', 'Приключение', 120, 12, CURRENT_DATE - 60),
    ('Спокойный горизонт', 'Боевик', 95, 18, CURRENT_DATE - 15),
    ('Алейша 2', 'Триллер', 110, 16, CURRENT_DATE - 50),
    ('Миграция', 'Документальный', 70, 16, CURRENT_DATE - 10),
    ('Новый день', 'Фантастика', 130, 12, CURRENT_DATE - 36),
    ('Алеша: Начало', 'Боевик', 140, 18, CURRENT_DATE - 30),
    ('Ночь в лесу', 'Ужасы', 98, 18, CURRENT_DATE - 45),
    ('Алеша 3', 'Приключение', 125, 12, CURRENT_DATE - 10),
    ('Алеша: Финал', 'Фантастика', 150, 16, CURRENT_DATE),
    ('Алеша: Возвращение', 'Драма', 105, 12, CURRENT_DATE + 10),
    ('Алеша: Судный день', 'Боевик', 130, 16, CURRENT_DATE + 20),
    ('Письма из прошлого', 'Драма', 130, 16, CURRENT_DATE - 70),
    ('Долгая дорога', 'Драма', 140, 18, CURRENT_DATE - 42),
    ('Тишина', 'Драма', 120, 16, CURRENT_DATE - 10),
    ('Волшебный лес', 'Мультфильм', 85, 0, CURRENT_DATE - 50),
    ('Приключения лисёнка', 'Мультфильм', 90, 6, CURRENT_DATE - 35),
    ('Затерянный остров', 'Мультфильм', 95, 6, CURRENT_DATE - 20),
    ('Путешествие к звёздам', 'Мультфильм', 100, 0, CURRENT_DATE + 9),
    ('Последний свидетель', 'Триллер', 115, 18, CURRENT_DATE + 15),
    ('Ночная станция', 'Триллер', 100, 16, CURRENT_DATE + 12),
    ('Неудачный отпуск', 'Комедия', 95, 12, CURRENT_DATE + 5),
    ('Случайная встреча', 'Комедия', 100, 16, CURRENT_DATE - 40),
    ('Большие неприятности', 'Комедия', 90, 12, CURRENT_DATE - 25),
    ('Соседи', 'Комедия', 110, 16, CURRENT_DATE + 8),
    ('А Алёши здесь тихие', 'Военная драма', 125, 12, CURRENT_DATE - 48),
    ('Крепкий Алёшка', 'Боевик', 115, 16, CURRENT_DATE - 32),
    ('Алёшин Клуб', 'Психологический триллер', 130, 18, CURRENT_DATE - 26),
    ('Унесённые Алёшей', 'Мультфильм', 110, 6, CURRENT_DATE - 39),
    ('Алёша с Уолл-Стрит', 'Криминальная комедия', 150, 18, CURRENT_DATE - 21),
    ('Алёша и Максов камень', 'Фэнтези', 140, 6, CURRENT_DATE - 35),
    ('Бесславные Алёши', 'Военный боевик', 145, 18, CURRENT_DATE - 28),
    ('Молчание Алёш', 'Триллер', 115, 18, CURRENT_DATE - 19),
    ('Игра Алёш', 'Фэнтези', 135, 16, CURRENT_DATE - 12),
    ('Теория Большого Алёши', 'Комедия', 95, 12, CURRENT_DATE - 8),
    ('Алёшины заводи', 'Уся', 105, 16, CURRENT_DATE - 5);

-- Для части фильмов дата окончания проката известна.
UPDATE movies
SET end_date = CASE
    WHEN title = 'Письма из прошлого' THEN premiere_date + 45
    WHEN title = 'Ночь в лесу' THEN premiere_date + 40
    WHEN title = 'Миграция' THEN premiere_date + 35
    WHEN title = 'Алеша: Возвращение' THEN premiere_date + 30
END
WHERE title IN ('Письма из прошлого', 'Ночь в лесу', 'Миграция', 'Алеша: Возвращение');

-- Сеансы: один случайный фильм на каждый зал и временной слот.
INSERT INTO sessions (movie_id, hall_id, start_time, base_price)
WITH pre_sessions AS (
    SELECT
        movie_id,
        hall_id,
        day + start_hour AS start_time,
        ROW_NUMBER() OVER (
            PARTITION BY hall_id, day, start_hour
            ORDER BY RANDOM()
        ) AS rn
    FROM (
        SELECT hall_id, day
        FROM (
            SELECT CURRENT_DATE + n AS day
            FROM GENERATE_SERIES(-60, 20) AS g(n)
        ) AS days
        CROSS JOIN halls
    ) AS hall_days
    CROSS JOIN (
        VALUES (TIME '10:00'), (TIME '13:30'), (TIME '17:00'), (TIME '20:30')
    ) AS t(start_hour)
    JOIN movies m ON day >= m.premiere_date
        AND (m.end_date IS NULL OR day <= m.end_date)
        AND m.duration_minutes <= 195
)
SELECT
    movie_id,
    hall_id,
    start_time,
    CASE
        WHEN start_time::TIME = '10:00' THEN 250
        WHEN start_time::TIME = '13:30' THEN 350
        WHEN start_time::TIME = '17:00' THEN 450
        WHEN start_time::TIME = '20:30' THEN 550
    END
FROM pre_sessions
WHERE rn = 1;

-- Зрители
INSERT INTO viewers (full_name, birth_date, phone, loyalty_points)
SELECT
    (ARRAY['Артём', 'Максим', 'Андрей', 'Михаил', 'Рустам',
           'Алеша', 'Владимир', 'Роман', 'Иван', 'Никита'])[FLOOR(RANDOM() * 10)::INT + 1]
        || ' ' ||
    (ARRAY['Иванов', 'Петров', 'Кузнецов', 'Соловьев', 'Мозгов',
           'Волков', 'Морозов', 'Семенов', 'Захаров', 'Козлов'])[FLOOR(RANDOM() * 10)::INT + 1],
    CURRENT_DATE - 8 * 365 - FLOOR(RANDOM() * 67 * 365)::INT,
    '+7000000' || LPAD(n::TEXT, 4, '0'),
    FLOOR(RANDOM() * 501)::INT
FROM GENERATE_SERIES(1, 100) AS g(n);

WITH session_data AS MATERIALIZED (
    SELECT
        s.session_id,
        s.start_time,
        m.duration_minutes,
        m.age_rating,
        h.total_seats,
        CASE
            WHEN s.start_time > CURRENT_TIMESTAMP THEN 0.1 + RANDOM() * 0.2
            WHEN h.hall_number = 101 THEN 0.95 + RANDOM() * 0.05
            WHEN m.title IN ('Алеша', 'Алеша 3', 'Алеша: Начало', 'Волшебный лес')
                THEN 0.83 + RANDOM() * 0.17
            WHEN m.title IN ('Новый день', 'Долгая дорога', 'Алейша 2')
                THEN 0.04 + RANDOM() * 0.08
            ELSE 0.4 + RANDOM() * 0.45
        END AS occupancy,
        ARRAY(
            SELECT v.viewer_id
            FROM viewers v
            WHERE EXTRACT(YEAR FROM AGE(s.start_time::DATE, v.birth_date)) >= m.age_rating
            ORDER BY RANDOM()
        ) AS eligible_viewers
    FROM sessions s
    JOIN halls h ON h.hall_id = s.hall_id
    JOIN movies m ON m.movie_id = s.movie_id
    WHERE s.start_time <= CURRENT_TIMESTAMP
       OR (s.start_time < CURRENT_DATE + 3 AND h.hall_number IN (101, 102))
), occupied_seats AS (
    SELECT
        sd.*,
        seats.seat_index,
        sd.eligible_viewers[(ROW_NUMBER() OVER (
            PARTITION BY sd.session_id ORDER BY seats.seat_index
        ))::INT] AS viewer_id
    FROM session_data sd
    CROSS JOIN LATERAL (
        SELECT n AS seat_index
        FROM GENERATE_SERIES(1, sd.total_seats) AS g(n)
        ORDER BY RANDOM()
        LIMIT FLOOR(sd.total_seats * sd.occupancy)::INT
    ) AS seats
), ticket_data AS MATERIALIZED (
    SELECT
        os.*,
        CASE
            WHEN AGE(os.start_time::DATE, v.birth_date) < INTERVAL '18 years' THEN 'детский'
            WHEN AGE(os.start_time::DATE, v.birth_date) >= INTERVAL '65 years' THEN 'льготный'
            ELSE 'взрослый'
        END AS ticket_type,
        CASE
            WHEN os.start_time + os.duration_minutes * INTERVAL '1 minute' <= CURRENT_TIMESTAMP
                THEN 'использован'
            WHEN os.start_time <= CURRENT_TIMESTAMP THEN 'оплачен'
            WHEN RANDOM() < 0.3 THEN 'забронирован'
            ELSE 'оплачен'
        END AS status
    FROM occupied_seats os
    LEFT JOIN viewers v ON v.viewer_id = os.viewer_id
), point_payments AS (
    SELECT DISTINCT ON (td.viewer_id)
        td.session_id,
        td.seat_index,
        LEAST(v.loyalty_points, 100) AS points_spent
    FROM ticket_data td
    JOIN viewers v ON v.viewer_id = td.viewer_id
    WHERE td.status IN ('оплачен', 'использован') AND v.loyalty_points > 0
    ORDER BY td.viewer_id, RANDOM()
)

-- Билеты
INSERT INTO tickets (session_id, viewer_id, row_number, seat_number, ticket_type,
                     status, sales_channel, points_spent, purchase_time)
SELECT
    td.session_id,
    td.viewer_id,
    (td.seat_index - 1) / 10 + 1,
    (td.seat_index - 1) % 10 + 1,
    td.ticket_type,
    td.status,
    CASE WHEN RANDOM() < 0.65 THEN 'онлайн' ELSE 'касса' END,
    COALESCE(pp.points_spent, 0),
    LEAST(td.start_time, CURRENT_TIMESTAMP) - (1 + RANDOM() * 72) * INTERVAL '1 hour'
FROM ticket_data td
LEFT JOIN point_payments pp USING (session_id, seat_index)
WHERE td.viewer_id IS NOT NULL OR td.status <> 'забронирован';

WITH watched_movies AS (
    SELECT
        s.movie_id,
        t.viewer_id,
        MIN(s.start_time + m.duration_minutes * INTERVAL '1 minute') AS watched_at
    FROM tickets t
    JOIN sessions s ON s.session_id = t.session_id
    JOIN movies m ON m.movie_id = s.movie_id
    WHERE t.status = 'использован'
      AND t.viewer_id IS NOT NULL
    GROUP BY s.movie_id, t.viewer_id
)
INSERT INTO reviews (movie_id, viewer_id, rating, comment, created_at)
SELECT
    wm.movie_id,
    wm.viewer_id,
    CASE
        WHEN m.title IN ('Новый день', 'Долгая дорога', 'Алейша 2')
            THEN 1 + FLOOR(RANDOM() * 4)::INT
        ELSE 5 + FLOOR(RANDOM() * 6)::INT
    END,
    CASE
        WHEN m.title IN ('Новый день', 'Долгая дорога', 'Алейша 2') THEN 'Не понравился'
        ELSE 'Хороший фильм'
    END,
    LEAST(wm.watched_at + RANDOM() * INTERVAL '2 days', CURRENT_TIMESTAMP)
FROM watched_movies wm
JOIN movies m ON m.movie_id = wm.movie_id
WHERE RANDOM() < 0.35;

-- Товары из буфета
INSERT INTO concession_products (name, category, price)
VALUES
    ('Солёный попкорн S', 'Попкорн', 180),
    ('Солёный попкорн M', 'Попкорн', 250),
    ('Солёный попкорн L', 'Попкорн', 330),
    ('Карамельный попкорн S', 'Попкорн', 200),
    ('Карамельный попкорн M', 'Попкорн', 280),
    ('Карамельный попкорн L', 'Попкорн', 360),
    ('Сырный попкорн', 'Попкорн', 290),
    ('Вода', 'Напитки', 100),
    ('Кола 0.5 л', 'Напитки', 160),
    ('Кола 1 л', 'Напитки', 240),
    ('Апельсиновый сок', 'Напитки', 170),
    ('Яблочный сок', 'Напитки', 170),
    ('Чай', 'Напитки', 120),
    ('Кофе', 'Напитки', 190),
    ('Начос', 'Закуски', 260),
    ('Хот-дог', 'Закуски', 240),
    ('Чипсы', 'Закуски', 150),
    ('Шоколад', 'Сладости', 140),
    ('Мармелад', 'Сладости', 130),
    ('Мороженое', 'Сладости', 180);

-- Заказы из буфета
INSERT INTO concession_orders (viewer_id, order_time)
SELECT
    t.viewer_id,
    s.start_time - (5 + RANDOM() * 25) * INTERVAL '1 minute'
FROM tickets t
JOIN sessions s ON s.session_id = t.session_id
WHERE t.status = 'использован'
  AND RANDOM() < 0.025;

INSERT INTO concession_order_items (order_id, product_id, quantity, unit_price)
SELECT
    co.order_id,
    p.product_id,
    1 + FLOOR(RANDOM() * 3)::INT,
    p.price
FROM concession_orders co
CROSS JOIN LATERAL (
    SELECT cp.product_id, cp.price
    FROM concession_products cp
    WHERE co.order_id > 0
    ORDER BY RANDOM()
    LIMIT (1 + FLOOR(RANDOM() * 4))::INT
) AS p;

