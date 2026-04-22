-- ============================================================
-- BEFORE: Slow / Unoptimised Queries (15 examples)
-- sql-query-optimization / queries / before / slow_queries.sql
-- ============================================================
-- These queries work correctly but suffer from:
--   • Full table scans on large tables
--   • Missing indexes on filter/join columns
--   • Inefficient subqueries instead of JOINs/CTEs
--   • SELECT * pulling unnecessary columns
--   • Functions on indexed columns breaking index use
--   • Unfiltered aggregations on millions of rows
-- ============================================================


-- ── Q01: Total revenue per category (last 90 days) ──────────
-- Problem: No index on order_date; DISTINCT forces full scan
SELECT DISTINCT
    c.name                          AS category,
    SUM(oi.quantity * oi.unit_price) AS total_revenue
FROM   order_items oi, orders o, products p, categories c
WHERE  oi.order_id   = o.order_id
AND    oi.product_id = p.product_id
AND    p.category_id = c.category_id
AND    o.order_date >= NOW() - INTERVAL '90 days'
GROUP  BY c.name;


-- ── Q02: Top 10 customers by lifetime spend ──────────────────
-- Problem: Correlated subquery re-executes for every customer row
SELECT
    c.customer_id,
    c.full_name,
    (SELECT SUM(o2.total_amount)
     FROM   orders o2
     WHERE  o2.customer_id = c.customer_id
     AND    o2.status = 'delivered') AS lifetime_spend
FROM   customers c
ORDER  BY lifetime_spend DESC NULLS LAST
LIMIT  10;


-- ── Q03: Products never ordered ─────────────────────────────
-- Problem: NOT IN with subquery is slow; NULL in subquery can break results
SELECT *
FROM   products
WHERE  product_id NOT IN (
    SELECT product_id FROM order_items
);


-- ── Q04: Monthly order counts and revenue ───────────────────
-- Problem: EXTRACT() on timestamp disables any index on order_date
SELECT
    EXTRACT(YEAR  FROM order_date) AS yr,
    EXTRACT(MONTH FROM order_date) AS mo,
    COUNT(*)                        AS total_orders,
    SUM(total_amount)               AS total_revenue
FROM   orders
GROUP  BY yr, mo
ORDER  BY yr, mo;


-- ── Q05: Customers who placed > 5 orders in 2024 ────────────
-- Problem: Filtering with HAVING after full GROUP BY; no index on customer_id + order_date
SELECT
    customer_id,
    COUNT(*) AS order_count
FROM   orders
WHERE  EXTRACT(YEAR FROM order_date) = 2024
GROUP  BY customer_id
HAVING COUNT(*) > 5;


-- ── Q06: Average product rating with review count ───────────
-- Problem: SELECT * on products; no covering index for GROUP BY
SELECT *
FROM   products p
LEFT   JOIN reviews r ON r.product_id = p.product_id
GROUP  BY p.product_id;


-- ── Q07: Orders with payment failures ───────────────────────
-- Problem: Implicit JOIN syntax; no index on payments.status
SELECT o.order_id, o.customer_id, o.total_amount
FROM   orders o, payments py
WHERE  o.order_id  = py.order_id
AND    py.status   = 'failed'
AND    o.status   <> 'cancelled';


-- ── Q08: Stock below reorder threshold ──────────────────────
-- Problem: Full scan; no partial index for low-stock condition
SELECT *
FROM   products
WHERE  stock_qty < 50
ORDER  BY stock_qty ASC;


-- ── Q09: Customers inactive for 180+ days ───────────────────
-- Problem: Correlated subquery for MAX(order_date) per customer
SELECT c.customer_id, c.full_name, c.email
FROM   customers c
WHERE  (SELECT MAX(o.order_date)
        FROM   orders o
        WHERE  o.customer_id = c.customer_id) < NOW() - INTERVAL '180 days'
OR     (SELECT COUNT(*) FROM orders o WHERE o.customer_id = c.customer_id) = 0;


-- ── Q10: Revenue by payment method ──────────────────────────
-- Problem: Joins orders table unnecessarily; no index on method
SELECT py.method, SUM(py.amount) AS total_paid
FROM   payments py
JOIN   orders   o ON o.order_id = py.order_id
WHERE  py.status = 'success'
AND    o.status  = 'delivered'
GROUP  BY py.method
ORDER  BY total_paid DESC;


-- ── Q11: Product search by name ─────────────────────────────
-- Problem: Leading wildcard prevents B-tree index use
SELECT product_id, name, price
FROM   products
WHERE  name LIKE '%phone%';


-- ── Q12: Duplicate order check ──────────────────────────────
-- Problem: Self-join without indexes; quadratic complexity
SELECT DISTINCT a.order_id, a.customer_id, a.total_amount
FROM   orders a
JOIN   orders b ON a.customer_id = b.customer_id
               AND a.total_amount = b.total_amount
               AND a.order_date::DATE = b.order_date::DATE
               AND a.order_id <> b.order_id;


-- ── Q13: Category revenue share (%) ─────────────────────────
-- Problem: Nested subquery recalculates grand total for every row
SELECT
    c.name,
    SUM(oi.quantity * oi.unit_price) AS cat_revenue,
    ROUND(
        SUM(oi.quantity * oi.unit_price) /
        (SELECT SUM(oi2.quantity * oi2.unit_price) FROM order_items oi2) * 100,
        2
    ) AS revenue_pct
FROM   order_items oi
JOIN   products    p  ON p.product_id  = oi.product_id
JOIN   categories  c  ON c.category_id = p.category_id
GROUP  BY c.name;


-- ── Q14: Customers with orders in every month of 2024 ───────
-- Problem: Non-SARGable date filter; heavy subquery
SELECT customer_id
FROM   orders
WHERE  EXTRACT(YEAR FROM order_date) = 2024
GROUP  BY customer_id
HAVING COUNT(DISTINCT EXTRACT(MONTH FROM order_date)) = 12;


-- ── Q15: Latest order per customer ──────────────────────────
-- Problem: Correlated subquery in WHERE — N+1 pattern
SELECT *
FROM   orders o
WHERE  order_date = (
    SELECT MAX(order_date)
    FROM   orders o2
    WHERE  o2.customer_id = o.customer_id
);
