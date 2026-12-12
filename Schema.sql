-- =====================================================
-- SaaS Subscription Metrics | Schema (PostgreSQL)
-- =====================================================

DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS subscriptions;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS plans;

CREATE TABLE plans (
    plan_id        INT PRIMARY KEY,
    plan_name      VARCHAR(50)  NOT NULL,
    monthly_price  NUMERIC(10,2) NOT NULL CHECK (monthly_price > 0)
);

CREATE TABLE customers (
    customer_id          INT PRIMARY KEY,
    signup_date          DATE NOT NULL,
    country              VARCHAR(50),
    acquisition_channel  VARCHAR(50)
);

CREATE TABLE subscriptions (
    subscription_id  INT PRIMARY KEY,
    customer_id      INT NOT NULL REFERENCES customers(customer_id),
    plan_id          INT NOT NULL REFERENCES plans(plan_id),
    start_date       DATE NOT NULL,
    end_date         DATE,  -- NULL = still active
    CHECK (end_date IS NULL OR end_date > start_date)
);

CREATE TABLE payments (
    payment_id       SERIAL PRIMARY KEY,
    subscription_id  INT NOT NULL REFERENCES subscriptions(subscription_id),
    payment_date     DATE NOT NULL,
    amount           NUMERIC(10,2) NOT NULL CHECK (amount > 0)
);

CREATE INDEX idx_subs_customer  ON subscriptions(customer_id);
CREATE INDEX idx_pay_sub        ON payments(subscription_id);
CREATE INDEX idx_pay_date       ON payments(payment_date);
