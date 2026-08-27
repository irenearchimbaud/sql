//exo4.1 - 1

WITH average_rental_rate AS (
    SELECT AVG(rental_rate) AS avg_rate
    FROM film
)
SELECT
    f.film_id,
    f.title,
    f.rental_rate
FROM film f
CROSS JOIN average_rental_rate a
WHERE f.rental_rate > a.avg_rate
ORDER BY f.rental_rate DESC;


//exo4.1 - 2

WITH rental_stats AS (
    SELECT
        customer_id,
        COUNT(*) AS rental_count
    FROM rental
    GROUP BY customer_id
),
payment_stats AS (
    SELECT
        customer_id,
        SUM(amount) AS total_spent
    FROM payment
    GROUP BY customer_id
)
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    COALESCE(rs.rental_count, 0) AS rental_count,
    COALESCE(ps.total_spent, 0) AS total_spent
FROM customer c
LEFT JOIN rental_stats rs
    ON c.customer_id = rs.customer_id
LEFT JOIN payment_stats ps
    ON c.customer_id = ps.customer_id
ORDER BY total_spent DESC;

\c blogapp

//exo4.2 - 1

WITH RECURSIVE calendar AS (
    SELECT CURRENT_DATE AS date

    UNION ALL

    SELECT date + INTERVAL '1 day'
    FROM calendar
    WHERE date < CURRENT_DATE + INTERVAL '29 days'
)
SELECT
    date::DATE AS date,
    TO_CHAR(date, 'Day') AS day_name,
    CASE
        WHEN EXTRACT(ISODOW FROM date) IN (6, 7)
        THEN TRUE
        ELSE FALSE
    END AS is_weekend
FROM calendar
ORDER BY date;


//exo4.2 - 2

WITH RECURSIVE comment_tree AS (
    // Commentaires racines
    SELECT
        c.comment_id,
        c.post_id,
        c.parent_id,
        c.content,
        0 AS depth,
        c.comment_id::TEXT AS path
    FROM comments c
    WHERE c.parent_id IS NULL

    UNION ALL

//Commentaires enfants
    SELECT
        child.comment_id,
        child.post_id,
        child.parent_id,
        child.content,
        parent.depth + 1,
        parent.path || ' > ' || child.comment_id
    FROM comments child
    JOIN comment_tree parent
        ON child.parent_id = parent.comment_id
)
SELECT
    comment_id,
    post_id,
    REPEAT('    ', depth) || content AS comment,
    depth,
    path
FROM comment_tree
ORDER BY path;


\c pagila

//exo4.3 - 1

WITH film_rentals AS (
    SELECT
        c.name AS category,
        f.film_id,
        f.title,
        COUNT(r.rental_id) AS rental_count
    FROM film f
    JOIN film_category fc
        ON f.film_id = fc.film_id
    JOIN category c
        ON fc.category_id = c.category_id
    JOIN inventory i
        ON f.film_id = i.film_id
    JOIN rental r
        ON i.inventory_id = r.inventory_id
    GROUP BY
        c.name,
        f.film_id,
        f.title
),
ranked_films AS (
    SELECT
        category,
        title,
        rental_count,
        RANK() OVER (
            PARTITION BY category
            ORDER BY rental_count DESC
        ) AS film_rank
    FROM film_rentals
)
SELECT
    category,
    title,
    rental_count,
    film_rank
FROM ranked_films
WHERE film_rank <= 3
ORDER BY category, film_rank, title;

//exo4.3 -- 1
//diviser les clients en 5 niveaux de dépenses

WITH customer_spending AS (
    SELECT
        customer_id,
        SUM(amount) AS total_spent
    FROM payment
    GROUP BY customer_id
),
customer_levels AS (
    SELECT
        customer_id,
        total_spent,
        NTILE(5) OVER (
            ORDER BY total_spent DESC
        ) AS spending_level
    FROM customer_spending
)
SELECT
    c.first_name || ' ' || c.last_name AS customer_name,
    cl.total_spent,
    cl.spending_level
FROM customer_levels cl
JOIN customer c
    ON c.customer_id = cl.customer_id
ORDER BY cl.spending_level, cl.total_spent DESC;

//exo4.4 - 1

WITH rental_gaps AS (
    SELECT
        customer_id,
        rental_id,
        rental_date,
        LAG(rental_date) OVER (
            PARTITION BY customer_id
            ORDER BY rental_date
        ) AS previous_rental
    FROM rental
)
SELECT
    customer_id,
    rental_id,
    previous_rental,
    rental_date,
    rental_date - previous_rental AS gap
FROM rental_gaps
WHERE previous_rental IS NOT NULL
  AND rental_date - previous_rental > INTERVAL '30 days'
ORDER BY gap DESC;


//exo4.4 - 2

SELECT
    customer_id,
    payment_date,
    amount,
    FIRST_VALUE(amount) OVER (
        PARTITION BY customer_id
        ORDER BY payment_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS first_payment_amount,
    LAST_VALUE(amount) OVER (
        PARTITION BY customer_id
        ORDER BY payment_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS last_payment_amount
FROM payment
ORDER BY customer_id, payment_date;

//exo4.1 - 1
//Revenu cumulé par jour

WITH daily_revenue AS (
    SELECT
        payment_date::DATE AS day,
        SUM(amount) AS daily_revenue
    FROM payment
    GROUP BY payment_date::DATE
)
SELECT
    day,
    daily_revenue,
    SUM(daily_revenue) OVER (
        ORDER BY day
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_revenue
FROM daily_revenue
ORDER BY day;


//exo4.5 - 2

WITH daily_rentals AS (
    SELECT
        rental_date::DATE AS day,
        COUNT(*) AS rental_count
    FROM rental
    GROUP BY rental_date::DATE
)
SELECT
    day,
    rental_count,
    ROUND(
        AVG(rental_count) OVER (
            ORDER BY day
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS moving_avg_7_days
FROM daily_rentals
ORDER BY day;

//moyenne des 3 derniers paiements

SELECT
    customer_id,
    payment_date,
    amount,
    AVG(amount) OVER (
        PARTITION BY customer_id
        ORDER BY payment_date
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ) AS avg_last_3
FROM payment
ORDER BY customer_id, payment_date
LIMIT 30;


//LAST_VALUE avec toute la partition

SELECT
    rating,
    title,
    rental_rate,
    LAST_VALUE(rental_rate) OVER (
        PARTITION BY rating
        ORDER BY rental_rate
        ROWS BETWEEN UNBOUNDED PRECEDING
                 AND UNBOUNDED FOLLOWING
    ) AS max_rate_in_rating
FROM film
ORDER BY rating, rental_rate
LIMIT 30;


//somme des paiements sur les 3 derniers jours

SELECT
    payment_date::DATE AS day,
    amount,
    SUM(amount) OVER (
        ORDER BY payment_date::DATE
        RANGE BETWEEN INTERVAL '2 days' PRECEDING AND CURRENT ROW
    ) AS sum_last_3_days
FROM payment
ORDER BY day
LIMIT 20;


//exo4.6 - 1

SELECT
    c.customer_id,
    c.first_name,
    c.last_name
FROM customer c
WHERE c.customer_id NOT IN (
    SELECT DISTINCT r.customer_id
    FROM rental r
    JOIN inventory i
        ON r.inventory_id = i.inventory_id
    JOIN film f
        ON i.film_id = f.film_id
    WHERE f.rating = 'NC-17'
)
ORDER BY c.customer_id;


//exo4.6 - 2

WITH film_rental_counts AS (
    SELECT
        f.film_id,
        f.title,
        COUNT(r.rental_id) AS rental_count
    FROM film f
    LEFT JOIN inventory i
        ON f.film_id = i.film_id
    LEFT JOIN rental r
        ON i.inventory_id = r.inventory_id
    GROUP BY f.film_id, f.title
)
SELECT
    film_id,
    title,
    rental_count
FROM film_rental_counts
WHERE rental_count > (
    SELECT AVG(rental_count)
    FROM film_rental_counts
)
ORDER BY rental_count DESC;

//films dont le tarif est supérieur à la moyenne de leur rating

SELECT
    f.title,
    f.rating,
    f.rental_rate
FROM film f
WHERE f.rental_rate > (
    SELECT AVG(f2.rental_rate)
    FROM film f2
    WHERE f2.rating = f.rating
)
ORDER BY f.rating, f.rental_rate DESC;

//exo4.7 - 1
//acteurs qui n'ont jamais joué dans un film dhorreur

SELECT
    a.actor_id,
    a.first_name,
    a.last_name
FROM actor a
WHERE NOT EXISTS (
    SELECT 1
    FROM film_actor fa
    JOIN film f
        ON fa.film_id = f.film_id
    JOIN film_category fc
        ON f.film_id = fc.film_id
    JOIN category c
        ON fc.category_id = c.category_id
    WHERE fa.actor_id = a.actor_id
      AND c.name = 'Horror'
)
ORDER BY a.last_name, a.first_name;


//exo4.2 - 2
//films loués par le client ID 1

SELECT
    f.film_id,
    f.title
FROM film f
WHERE EXISTS (
    SELECT 1
    FROM inventory i
    JOIN rental r
        ON i.inventory_id = r.inventory_id
    WHERE i.film_id = f.film_id
      AND r.customer_id = 1
)
ORDER BY f.title;


//top 3 des films par catégorie

WITH film_rentals AS (
    SELECT
        c.name AS category,
        f.title,
        COUNT(r.rental_id) AS rental_count,
        ROW_NUMBER() OVER (
            PARTITION BY c.name
            ORDER BY COUNT(r.rental_id) DESC
        ) AS ranking
    FROM film f
    JOIN film_category fc
        ON f.film_id = fc.film_id
    JOIN category c
        ON fc.category_id = c.category_id
    JOIN inventory i
        ON f.film_id = i.film_id
    JOIN rental r
        ON i.inventory_id = r.inventory_id
    GROUP BY c.name, f.title
)
SELECT
    category,
    title,
    rental_count,
    ranking
FROM film_rentals
WHERE ranking <= 3
ORDER BY category, ranking;


//analyse des écarts entre les locations

WITH rental_gaps AS (
    SELECT
        customer_id,
        rental_date,
        LAG(rental_date) OVER (
            PARTITION BY customer_id
            ORDER BY rental_date
        ) AS prev_rental
    FROM rental
)
SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    rg.prev_rental,
    rg.rental_date,
    EXTRACT(
        DAY FROM rg.rental_date - rg.prev_rental
    ) AS gap_days
FROM rental_gaps rg
JOIN customer c
    ON rg.customer_id = c.customer_id
WHERE rg.prev_rental IS NOT NULL
  AND rg.rental_date - rg.prev_rental > INTERVAL '90 days'
ORDER BY gap_days DESC;
