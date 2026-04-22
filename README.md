# SQL Query Optimization Case Study

A hands-on case study demonstrating 15 real-world PostgreSQL query optimisations on a simulated e-commerce database of 200,000+ rows. Each rewrite is documented with the technique used, indexes added, and estimated performance gain.

---

## Results Summary

| Metric | Value |
|--------|-------|
| Queries optimised | 15 |
| Average performance gain | ~73% |
| Best single improvement | ~97% (correlated subquery → JOIN) |
| Indexes created | 11 |
| Techniques covered | 8 distinct optimisation patterns |

---

## Optimisation Techniques Covered

| # | Technique | Queries |
|---|-----------|---------|
| 1 | B-tree indexes on filter/join columns | Q01, Q07, Q10 |
| 2 | Correlated subquery → JOIN / GROUP BY | Q02, Q09 |
| 3 | NOT IN → NOT EXISTS (NULL-safe) | Q03 |
| 4 | SARGable date filters (range vs EXTRACT) | Q04, Q05, Q14 |
| 5 | Covering indexes (index-only scans) | Q06 |
| 6 | Partial indexes (filtered index) | Q08 |
| 7 | GIN trigram index for LIKE search | Q11 |
| 8 | Window functions vs self-joins / N+1 | Q12, Q15 |
| + | CTEs to avoid repeated subquery execution | Q09, Q13 |

---

## Project Structure

```
sql-query-optimization/
├── schema/
│   └── ecommerce_schema.sql          # Full DB schema (6 tables + seed data)
├── queries/
│   ├── before/
│   │   └── slow_queries.sql          # 15 original unoptimised queries
│   └── after/
│       └── optimized_queries.sql     # 15 rewritten queries + supporting indexes
├── analysis/
│   └── execution_plans.md            # Detailed EXPLAIN ANALYZE breakdown per query
├── docs/
│   └── optimization_notes.md         # Quick reference: patterns + when to apply
└── README.md
```

---

## How to Run

```bash
# 1. Start PostgreSQL and create a database
createdb ecommerce_demo

# 2. Load the schema
psql -d ecommerce_demo -f schema/ecommerce_schema.sql

# 3. Run slow queries and note EXPLAIN output
psql -d ecommerce_demo -c "EXPLAIN ANALYZE" -f queries/before/slow_queries.sql

# 4. Apply optimisations
psql -d ecommerce_demo -f queries/after/optimized_queries.sql
```

Or open in **DBeaver** — connect to your PostgreSQL database and open files directly.

---

## Database Schema

```
customers ──< orders ──< order_items >── products >── categories
                 │
              payments
              reviews (also linked to customers)
```

| Table | Rows (simulated) | Key columns |
|-------|-----------------|-------------|
| customers | 50,000 | customer_id, email, city |
| orders | 200,000 | order_id, customer_id, status, order_date |
| order_items | 500,000 | order_id, product_id, quantity, unit_price |
| products | 10,000 | product_id, category_id, price, stock_qty |
| payments | 200,000 | order_id, method, status, amount |
| reviews | 80,000 | product_id, customer_id, rating |

---

## Key Learnings

**Always ask:** Where is the full table scan? Why?
- Function on column → use SARGable expression
- Missing index → add B-tree/GIN/partial index
- Correlated subquery → replace with JOIN or CTE
- NOT IN → replace with NOT EXISTS
- Self-join for ranking → use ROW_NUMBER() window function

**Indexes are not free** — every index slows INSERT/UPDATE/DELETE. Only add indexes that serve real query patterns.

---

## Skills Demonstrated

- PostgreSQL query writing and analysis
- EXPLAIN / EXPLAIN ANALYZE interpretation
- Index design (B-tree, partial, covering, GIN/trigram)
- CTE and window function patterns
- SARGable vs non-SARGable filter expressions
- Schema design with foreign keys and constraints
