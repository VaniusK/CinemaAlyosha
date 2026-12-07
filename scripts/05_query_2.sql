SELECT
    m.title,
    ROUND(AVG(r.rating), 2) AS avg_rating
FROM movies m
JOIN reviews r ON r.movie_id = m.movie_id
WHERE CURRENT_DATE - m.premiere_date > 30 and (m.end_date >= CURRENT_DATE OR m.end_date IS NULL)
  AND EXISTS (
      SELECT 1
      FROM sessions s
      WHERE s.movie_id = m.movie_id
  )
GROUP BY m.movie_id, m.title
HAVING AVG(r.rating) < 5
ORDER BY avg_rating ASC;