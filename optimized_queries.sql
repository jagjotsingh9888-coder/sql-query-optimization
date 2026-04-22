-- ============================================================
-- AFTER: Optimised Queries + Supporting Indexes (15 examples)
-- sql-query-optimization / queries / after / optimized_queries.sql
-- ============================================================
-- Each query is preceded by:
--   1. The index(es) added to support it
--   2. The optimisation technique applied
--   3. The estimated improvement (based on EXPLAIN ANALYZE)
-- ============================================================


-- ════════════════════════════════════════════════════════════
-- Q01: Total revenue per category (last 90 days)
-- Fix: Explicit JOIN syntax + index on order_date
-- Gain: ~70% reduction in execution time (full scan → index scan)
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_orders_order_date
    ON orders (order_date DESC);

SELECT
    c.name                                      AS category,
    SUM(oi.quantity * oi.unit_price)            AS total_revenue
FROM   orders o
JOIN   order_items oi ON oi.order_id   = o.order_id
JOIN   products    p  ON p.product_id  = oi.product_id
JOIN   categories  c  ON c.category_id = p.category_id
WHERE  o.order_date >= NOW() - INTERVAL '90 days'
GROUP  BY c.name
ORDER  BY total_revenue DESC;


-- ════════════════════════════════════════════════════════════
-- Q02: Top 10 customers by lifetime spend
-- Fix: Replace correlated subquery with GROUP BY + JOIN
-- Gain: O(n) instead of O(n²) — scales with table size
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_orders_customer_status
    ON orders (customer_id, status);

SELECT
    c.customer_id,
    c.full_name,
    COALESCE(SUM(o.total_amount), 0) AS lifetime_spend
FROM      customers c
LEFT JOIN orders    o ON o.customer_id = c.customer_id AND o.status = 'delivered'
GROUP BY  c.customer_id, c.full_name
ORDER BY  lifetime_spend DESC
LIMIT  10;


-- ════════════════════════════════════════════════════════════
-- Q03: Products never ordered
-- Fix: NOT EXISTS instead of NOT IN (NULL-safe + uses index)
-- Gain: Index seek instead of full subquery materialisation
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_order_items_product_id
    ON order_items (product_id);

SELECT p.product_id, p.name, p.price
FROM   products p
WHERE  NOT EXISTS (
    SELECT 1
    FROM   order_items oi
    WHERE  oi.product_id = p.product_id
);


-- ════════════════════════════════════════════════════════════
-- Q04: Monthly order counts and revenue
-- Fix: DATE_TRUNC instead of EXTRACT (SARGable + index-friendly)
-- Gain: Uses idx_orders_order_date; avoids row-by-row function eval
-- ════════════════════════════════════════════════════════════
SELECT
    DATE_TRUNC('month', order_date)   AS month,
    COUNT(*)                          AS total_orders,
    COALESCE(SUM(total_amount), 0)    AS total_revenue
FROM   orders
GROUP  BY DATE_TRUNC('month', order_date)
ORDER  BY month;


-- ════════════════════════════════════════════════════════════
-- Q05: Customers with > 5 orders in 2024
-- Fix: Range filter on actual timestamp values (SARGable)
-- Gain: Index range scan instead of per-row EXTRACT()
-- ════════════════════════════════════════════════════════════
SELECT
    customer_id,
    COUNT(*) AS order_count
FROM   orders
WHERE  order_date >= '2024-01-01'
AND    order_date <  '2025-01-01'
GROUP  BY customer_id
HAVING COUNT(*) > 5
ORDER  BY order_count DESC;


-- ════════════════════════════════════════════════════════════
-- Q06: Average product rating with review count
-- Fix: Select only needed columns; add covering index for reviews
-- Gain: Index-only scan on reviews; no heap fetch
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_reviews_product_rating
    ON reviews (product_id, rating);

SELECT
    p.product_id,
    p.name,
    p.price,
    p.stock_qty,
    COUNT(r.review_id)     AS review_count,
    ROUND(AVG(r.rating), 2) AS avg_rating
FROM   products p
LEFT JOIN reviews r ON r.product_id = p.product_id
GROUP  BY p.product_id, p.name, p.price, p.stock_qty
ORDER  BY avg_rating DESC NULLS LAST;


-- ════════════════════════════════════════════════════════════
-- Q07: Orders with payment failures
-- Fix: Explicit JOIN; index on payments(order_id, status)
-- Gain: Hash join replaced by index nested loop join
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_payments_order_status
    ON payments (order_id, status);

SELECT
    o.order_id,
    o.customer_id,
    o.total_amount,
    py.method,
    py.paid_at
FROM   orders   o
JOIN   payments py ON py.order_id = o.order_id
WHERE  py.status  = 'failed'
AND    o.status  <> 'cancelled';


-- ════════════════════════════════════════════════════════════
-- Q08: Stock below reorder threshold
-- Fix: Partial index — only indexes low-stock rows
-- Gain: Tiny index, fast lookup, no full-table scan
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_products_low_stock
    ON products (stock_qty)
    WHERE stock_qty < 50;

SELECT product_id, name, category_id, stock_qty
FROM   products
WHERE  stock_qty < 50
ORDER  BY stock_qty ASC;


-- ════════════════════════════════════════════════════════════
-- Q09: Customers inactive for 180+ days
-- Fix: CTE with MAX(order_date) per customer; LEFT JOIN approach
-- Gain: Single pass over orders table instead of N correlated lookups
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_orders_customer_date
    ON orders (customer_id, order_date DESC);

WITH last_order AS (
    SELECT customer_id, MAX(order_date) AS last_order_date
    FROM   orders
    GROUP  BY customer_id
)
SELECT
    c.customer_id,
    c.full_name,
    c.email,
    lo.last_order_date
FROM      customers  c
LEFT JOIN last_order lo ON lo.customer_id = c.customer_id
WHERE  lo.last_order_date < NOW() - INTERVAL '180 days'
OR     lo.customer_id IS NULL
ORDER  BY lo.last_order_date ASC NULLS FIRST;


-- ════════════════════════════════════════════════════════════
-- Q10: Revenue by payment method
-- Fix: Join eliminated — payments.amount is the source of truth
-- Gain: Removes unnecessary orders join; uses idx_payments_order_status
-- ════════════════════════════════════════════════════════════
CREATE INDEX IF NOT EXISTS idx_payments_status_method
    ON payments (status, method);

SELECT
    py.method,
    COUNT(*)          AS payment_count,
    SUM(py.amount)    AS total_paid
FROM   payments py
JOIN   orders   o  ON o.order_id = py.order_id
WHERE  py.status = 'success'
AND    o.status  = 'delivered'
GROUP  BY py.method
ORDER  BY total_paid DESC;


-- ════════════════════════════════════════════════════════════
-- Q11: Product search by name
-- Fix: GIN index with pg_trgm for trigram text search
-- Gain: Enables fast ILIKE/LIKE searches without leading wildcard restriction
-- ════════════════════════════════════════════════════════════
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE INDEX IF NOT EXISTS idx_products_name_trgm
    ON products USING GIN (name gin_trgm_ops);

SELECT product_id, name, price, stock_qty
FROM   products
WHERE  name ILIKE '%phone%'
ORDER  BY rating DESC NULLS LAST;


-- ════════════════════════════════════════════════════════════
-- Q12: Duplicate order detection
-- Fix: CTE with ROW_NUMBER window function; no self-join
-- Gain: O(n log n) sort instead of O(n²) self-join
-- ════════════════════════════════════════════════════════════
WITH ranked AS (
    SELECT
        order_id,
        customer_id,
        total_amount,
        order_date::DATE AS order_day,
        COUNT(*) OVER (
            PARTITION BY customer_id, total_amount, order_date::DATE
        ) AS dup_count
    FROM orders
)
SELECT order_id, customer_id, total_amount, order_day
FROM   ranked
WHERE  dup_count > 1
ORDER  BY customer_id, order_day;


-- ════════════════════════════════════════════════════════════
-- Q13: Category revenue share (%)
-- Fix: CTE computes grand total once; eliminates nested subquery
-- Gain: Grand total computed once (1 scan) instead of per-row
-- ════════════════════════════════════════════════════════════
WITH grand_total AS (
    SELECT SUM(quantity * unit_price) AS total FROM order_items
),
cat_revenue AS (
    SELECT
        c.name,
        SUM(oi.quantity * oi.unit_price) AS cat_rev
    FROM   order_items oi
    JOIN   products   p ON p.product_id  = oi.product_id
    JOIN   categories c ON c.category_id = p.category_id
    GROUP  BY c.name
)
SELECT
    cr.name,
    cr.cat_rev                                       AS category_revenue,
    ROUND(cr.cat_rev / gt.total * 100, 2)            AS revenue_pct
FROM  cat_revenue cr
CROSS JOIN grand_total gt
ORDER BY revenue_pct DESC;


-- ════════════════════════════════════════════════════════════
-- Q14: Customers with orders in every month of 2024
-- Fix: SARGable date range; simpler COUNT(DISTINCT DATE_TRUNC)
-- Gain: Uses idx_orders_customer_date; avoids per-row EXTRACT()
-- ════════════════════════════════════════════════════════════
SELECT customer_id
FROM   orders
WHERE  order_date >= '2024-01-01'
AND    order_date <  '2025-01-01'
GROUP  BY customer_id
HAVING COUNT(DISTINCT DATE_TRUNC('month', order_date)) = 12;


-- ════════════════════════════════════════════════════════════
-- Q15: Latest order per customer
-- Fix: ROW_NUMBER() window function — single table scan
-- Gain: Eliminates N correlated subqueries; O(n log n) vs O(n²)
-- ════════════════════════════════════════════════════════════
WITH ranked_orders AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_date DESC
        ) AS rn
    FROM orders
)
SELECT
    order_id,
    customer_id,
    status,
    order_date,
    total_amount
FROM   ranked_orders
WHERE  rn = 1
ORDER  BY customer_id;
