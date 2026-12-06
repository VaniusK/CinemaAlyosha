CREATE OR REPLACE VIEW v_genre_popularity AS
WITH movie_tickets AS (
    SELECT
        s.movie_id,
        COUNT(t.ticket_id) AS tickets_count
    FROM sessions s
    JOIN tickets t ON t.session_id = s.session_id
    WHERE t.status IN ('оплачен', 'использован')
    GROUP BY s.movie_id
),
movie_reviews AS (
    SELECT
        r.movie_id,
        SUM(r.rating) AS rating_sum,
        COUNT(r.review_id) AS reviews_count
    FROM reviews r
    GROUP BY r.movie_id
),
genre_stats AS (
    SELECT
        m.age_rating,
        m.genre,
        COALESCE(SUM(mt.tickets_count), 0) AS total_tickets,
        ROUND(SUM(mr.rating_sum)::NUMERIC / NULLIF(SUM(mr.reviews_count), 0), 2) AS avg_rating
    FROM movies m
    LEFT JOIN movie_tickets mt ON mt.movie_id = m.movie_id
    LEFT JOIN movie_reviews mr ON mr.movie_id = m.movie_id
    GROUP BY m.age_rating, m.genre
)
SELECT
    age_rating,
    genre,
    total_tickets,
    avg_rating,
    DENSE_RANK() OVER (
        PARTITION BY age_rating
        ORDER BY total_tickets DESC, avg_rating DESC NULLS LAST
    ) AS popularity_rank
FROM genre_stats
ORDER BY age_rating ASC, popularity_rank ASC, genre ASC;