-- =====================================================
-- Sample data generated in pure SQL (reproducible)
-- 500 customers, ~40% churn, monthly payments in 2025
-- =====================================================

SELECT setseed(0.42);

INSERT INTO plans VALUES
    (1, 'Basic', 10.00),
    (2, 'Pro', 30.00),
    (3, 'Enterprise', 100.00);

INSERT INTO customers (customer_id, signup_date, country, acquisition_channel)
SELECT
    g,
    DATE '2025-01-01' + (random() * 330)::int,
    (ARRAY['India','USA','UK','Germany','Canada'])[1 + floor(random() * 5)::int],
    (ARRAY['Organic','Paid Ads','Referral','Email'])[1 + floor(random() * 4)::int]
FROM generate_series(1, 500) AS g;

-- One subscription per customer; ~40% cancel 1-8 months after signup
INSERT INTO subscriptions (subscription_id, customer_id, plan_id, start_date, end_date)
SELECT
    customer_id,
    customer_id,
    plan_id,
    signup_date,
    CASE WHEN end_candidate <= DATE '2025-12-31' THEN end_candidate END
FROM (
    SELECT
        c.customer_id,
        c.signup_date,
        (ARRAY[1,1,1,2,2,3])[1 + floor(random() * 6)::int] AS plan_id,
        CASE WHEN random() < 0.40
             THEN c.signup_date + (30 + random() * 240)::int
        END AS end_candidate
    FROM customers c
) t;

-- One payment per month while the subscription is active
INSERT INTO payments (subscription_id, payment_date, amount)
SELECT
    s.subscription_id,
    d::date,
    pl.monthly_price
FROM subscriptions s
JOIN plans pl ON pl.plan_id = s.plan_id
CROSS JOIN LATERAL generate_series(
    s.start_date::timestamp,
    COALESCE(s.end_date, DATE '2025-12-31')::timestamp,
    INTERVAL '1 month'
) AS d;
