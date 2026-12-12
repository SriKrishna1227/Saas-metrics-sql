# SaaS Subscription Metrics in SQL

A pure-SQL project that models a subscription business and answers the questions product teams ask every week: **How fast is MRR growing? Who is churning? Which channels bring the most valuable customers?**

Built on PostgreSQL. No BI tool, no external data. Everything is generated and analysed in SQL.

## Business questions answered

| # | Question | SQL techniques |
|---|----------|----------------|
| 1 | What is MRR and its month-over-month growth? | CTE, `LAG` |
| 2 | What is cumulative revenue over time? | Window `SUM() OVER` |
| 3 | What is the monthly churn rate? | CTEs, date spine with `generate_series` |
| 4 | How well does each signup cohort retain? | Cohort analysis, `age()`, `COUNT DISTINCT` |
| 5 | Which acquisition channel has the highest LTV? | Multi-table joins, aggregation |
| 6 | Who are the top customers per plan? | `DENSE_RANK() OVER (PARTITION BY ...)` |
| 7 | Which plan churns the most? | `COUNT(*) FILTER (WHERE ...)` |
| 8 | Is the data trustworthy? | Data quality checks with `UNION ALL` |

## Data model

```
plans (1) ---< subscriptions >--- (1) customers
                    |
                    +---< payments
```

- **plans**: Basic, Pro, Enterprise with monthly prices
- **customers**: signup date, country, acquisition channel
- **subscriptions**: plan, start date, end date (`NULL` = active)
- **payments**: one row per billing month

## How to run

```bash
createdb saas_metrics
psql saas_metrics -f 01_schema.sql
psql saas_metrics -f 02_sample_data.sql
psql saas_metrics -f 03_analysis_queries.sql
```

Sample data (500 customers, about 40% churn) is generated entirely in SQL with a fixed seed, so results are reproducible.

## Repo structure

```
saas-metrics-sql/
├── 01_schema.sql           # tables, constraints, indexes
├── 02_sample_data.sql      # reproducible data generator
├── 03_analysis_queries.sql # 8 analytical queries
└── README.md
```

## Key insights to look for

- Which plan has the highest churn, and whether Enterprise revenue offsets it.
- Retention curves: how many customers are still paying after 3 and 6 months.
- Which channel gives the best LTV, not just the most signups.

> After running the queries, replace this section with your actual numbers, e.g. "Referral customers had 22% higher LTV than Paid Ads."

## Skills demonstrated

Data modeling, constraints and indexing, CTEs, window functions, cohort analysis, date-series generation, data quality validation.
