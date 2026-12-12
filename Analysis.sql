-- =====================================================
-- SaaS Subscription Metrics | Analysis Queries
-- =====================================================


-- 1. MRR and month-over-month growth (CTE + LAG)
WITH monthly AS (
    SELECT
        date_trunc('month', payment_date)::date AS month,
        SUM(amount) AS mrr
    FROM payments
    GROUP BY 1
)
SELECT
    month,
    mrr,
    LAG(mrr) OVER (ORDER BY month) AS prev_mrr,
    ROUND(100.0 * (mrr - LAG(mrr) OVER (ORDER BY month))
          / NULLIF(LAG(mrr) OVER (ORDER BY month), 0), 2) AS mom_growth_pct
FROM monthly
ORDER BY month;


-- 2. Running total revenue (window function)
SELECT
    date_trunc('month', payment_date)::date AS month,
    SUM(amount) AS revenue,
    SUM(SUM(amount)) OVER (ORDER BY date_trunc('month', payment_date)) AS cumulative_revenue
FROM payments
GROUP BY 1
ORDER BY 1;


-- 3. Monthly customer churn rate
WITH months AS (
    SELECT generate_series(DATE '2025-01-01', DATE '2025-12-01', INTERVAL '1 month')::date AS month
),
active_at_start AS (
    SELECT m.month, COUNT(*) AS active_customers
    FROM months m
    JOIN subscriptions s
      ON s.start_date < m.month
     AND (s.end_date IS NULL OR s.end_date >= m.month)
    GROUP BY m.month
),
churned AS (
    SELECT date_trunc('month', end_date)::date AS month, COUNT(*) AS churned_customers
    FROM subscriptions
    WHERE end_date IS NOT NULL
      AND start_date < date_trunc('month', end_date)
    GROUP BY 1
)
SELECT
    a.month,
    a.active_customers,
    COALESCE(c.churned_customers, 0) AS churned_customers,
    ROUND(100.0 * COALESCE(c.churned_customers, 0) / a.active_customers, 2) AS churn_rate_pct
FROM active_at_start a
LEFT JOIN churned c ON c.month = a.month
ORDER BY a.month;


-- 4. Cohort retention (signup month vs. months since signup)
WITH cohorts AS (
    SELECT customer_id, date_trunc('month', signup_date)::date AS cohort_month
    FROM customers
),
activity AS (
    SELECT DISTINCT
        s.customer_id,
        date_trunc('month', p.payment_date)::date AS activity_month
    FROM payments p
    JOIN subscriptions s ON s.subscription_id = p.subscription_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS size
    FROM cohorts
    GROUP BY 1
)
SELECT
    co.cohort_month,
    (EXTRACT(YEAR  FROM age(a.activity_month, co.cohort_month)) * 12
   + EXTRACT(MONTH FROM age(a.activity_month, co.cohort_month)))::int AS months_since_signup,
    COUNT(DISTINCT a.customer_id) AS retained_customers,
    cs.size AS cohort_size,
    ROUND(100.0 * COUNT(DISTINCT a.customer_id) / cs.size, 1) AS retention_pct
FROM cohorts co
JOIN activity a     ON a.customer_id = co.customer_id
JOIN cohort_size cs ON cs.cohort_month = co.cohort_month
GROUP BY co.cohort_month, months_since_signup, cs.size
ORDER BY co.cohort_month, months_since_signup;


-- 5. Average customer lifetime value by acquisition channel
SELECT
    c.acquisition_channel,
    COUNT(DISTINCT c.customer_id) AS customers,
    SUM(p.amount) AS total_revenue,
    ROUND(SUM(p.amount) / COUNT(DISTINCT c.customer_id), 2) AS avg_ltv
FROM customers c
JOIN subscriptions s ON s.customer_id = c.customer_id
JOIN payments p      ON p.subscription_id = s.subscription_id
GROUP BY c.acquisition_channel
ORDER BY avg_ltv DESC;


-- 6. Top 3 customers per plan by revenue (DENSE_RANK)
WITH customer_revenue AS (
    SELECT
        s.plan_id,
        s.customer_id,
        SUM(p.amount) AS revenue
    FROM subscriptions s
    JOIN payments p ON p.subscription_id = s.subscription_id
    GROUP BY s.plan_id, s.customer_id
),
ranked AS (
    SELECT
        *,
        DENSE_RANK() OVER (PARTITION BY plan_id ORDER BY revenue DESC) AS rnk
    FROM customer_revenue
)
SELECT pl.plan_name, r.customer_id, r.revenue, r.rnk
FROM ranked r
JOIN plans pl ON pl.plan_id = r.plan_id
WHERE r.rnk <= 3
ORDER BY pl.plan_name, r.rnk;


-- 7. Revenue and churn share by plan
SELECT
    pl.plan_name,
    COUNT(*) AS subscriptions,
    COUNT(*) FILTER (WHERE s.end_date IS NOT NULL) AS churned,
    ROUND(100.0 * COUNT(*) FILTER (WHERE s.end_date IS NOT NULL) / COUNT(*), 1) AS churn_pct
FROM subscriptions s
JOIN plans pl ON pl.plan_id = s.plan_id
GROUP BY pl.plan_name
ORDER BY churn_pct DESC;


-- 8. Data quality checks (each should return 0 rows / 0 count)
SELECT 'subscriptions without customer' AS check_name, COUNT(*) AS issues
FROM subscriptions s LEFT JOIN customers c ON c.customer_id = s.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'payments before subscription start', COUNT(*)
FROM payments p JOIN subscriptions s ON s.subscription_id = p.subscription_id
WHERE p.payment_date < s.start_date
UNION ALL
SELECT 'payments after subscription end', COUNT(*)
FROM payments p JOIN subscriptions s ON s.subscription_id = p.subscription_id
WHERE s.end_date IS NOT NULL AND p.payment_date > s.end_date
UNION ALL
SELECT 'duplicate payments (same sub + date)', COUNT(*)
FROM (
    SELECT subscription_id, payment_date
    FROM payments
    GROUP BY 1, 2
    HAVING COUNT(*) > 1
) d;
