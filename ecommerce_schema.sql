-- ============================================================
-- E-Commerce Database Schema
-- sql-query-optimization / schema / ecommerce_schema.sql
-- ============================================================
-- Run this file first to set up the database before
-- executing queries in queries/before/ or queries/after/
-- ============================================================

-- ── Drop tables if re-running ────────────────────────────────
DROP TABLE IF EXISTS order_items   CASCADE;
DROP TABLE IF EXISTS orders        CASCADE;
DROP TABLE IF EXISTS products      CASCADE;
DROP TABLE IF EXISTS categories    CASCADE;
DROP TABLE IF EXISTS customers     CASCADE;
DROP TABLE IF EXISTS payments      CASCADE;
DROP TABLE IF EXISTS reviews       CASCADE;

-- ── customers ────────────────────────────────────────────────
CREATE TABLE customers (
    customer_id   SERIAL        PRIMARY KEY,
    full_name     VARCHAR(100)  NOT NULL,
    email         VARCHAR(150)  UNIQUE NOT NULL,
    city          VARCHAR(80),
    state         VARCHAR(80),
    pincode       CHAR(6),
    created_at    TIMESTAMP     NOT NULL DEFAULT NOW(),
    is_active     BOOLEAN       NOT NULL DEFAULT TRUE
);

-- ── categories ───────────────────────────────────────────────
CREATE TABLE categories (
    category_id   SERIAL       PRIMARY KEY,
    name          VARCHAR(80)  NOT NULL UNIQUE,
    parent_id     INT          REFERENCES categories(category_id)
);

-- ── products ─────────────────────────────────────────────────
CREATE TABLE products (
    product_id    SERIAL          PRIMARY KEY,
    name          VARCHAR(200)    NOT NULL,
    category_id   INT             NOT NULL REFERENCES categories(category_id),
    price         NUMERIC(10, 2)  NOT NULL CHECK (price >= 0),
    stock_qty     INT             NOT NULL DEFAULT 0,
    rating        NUMERIC(3, 2)   CHECK (rating BETWEEN 0 AND 5),
    created_at    TIMESTAMP       NOT NULL DEFAULT NOW()
);

-- ── orders ───────────────────────────────────────────────────
CREATE TABLE orders (
    order_id      SERIAL       PRIMARY KEY,
    customer_id   INT          NOT NULL REFERENCES customers(customer_id),
    status        VARCHAR(20)  NOT NULL CHECK (status IN
                    ('pending','confirmed','shipped','delivered','cancelled','returned')),
    order_date    TIMESTAMP    NOT NULL DEFAULT NOW(),
    delivery_date TIMESTAMP,
    total_amount  NUMERIC(12, 2)
);

-- ── order_items ──────────────────────────────────────────────
CREATE TABLE order_items (
    item_id       SERIAL          PRIMARY KEY,
    order_id      INT             NOT NULL REFERENCES orders(order_id),
    product_id    INT             NOT NULL REFERENCES products(product_id),
    quantity      INT             NOT NULL CHECK (quantity > 0),
    unit_price    NUMERIC(10, 2)  NOT NULL,
    discount      NUMERIC(5, 2)   NOT NULL DEFAULT 0
);

-- ── payments ─────────────────────────────────────────────────
CREATE TABLE payments (
    payment_id    SERIAL          PRIMARY KEY,
    order_id      INT             NOT NULL REFERENCES orders(order_id),
    method        VARCHAR(30)     NOT NULL CHECK (method IN
                    ('UPI','Credit Card','Debit Card','Net Banking','COD','Wallet')),
    amount        NUMERIC(12, 2)  NOT NULL,
    status        VARCHAR(20)     NOT NULL CHECK (status IN ('success','failed','pending','refunded')),
    paid_at       TIMESTAMP
);

-- ── reviews ──────────────────────────────────────────────────
CREATE TABLE reviews (
    review_id     SERIAL      PRIMARY KEY,
    product_id    INT         NOT NULL REFERENCES products(product_id),
    customer_id   INT         NOT NULL REFERENCES customers(customer_id),
    rating        INT         NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text   TEXT,
    created_at    TIMESTAMP   NOT NULL DEFAULT NOW()
);

-- ============================================================
-- INDEXES (added in the optimization phase — see queries/after)
-- ============================================================
-- Baseline: only primary key indexes exist at this point.
-- Performance indexes are added progressively in after/ queries.

-- ── Seed: minimal reference data ────────────────────────────
INSERT INTO categories (name) VALUES
    ('Electronics'), ('Clothing'), ('Home & Kitchen'),
    ('Books'), ('Groceries'), ('Sports'), ('Toys');

INSERT INTO categories (name, parent_id) VALUES
    ('Laptops', 1), ('Smartphones', 1), ('Headphones', 1),
    ('Men', 2), ('Women', 2), ('Kids', 2);

SELECT 'Schema created successfully. Tables: ' ||
       string_agg(tablename, ', ' ORDER BY tablename)
FROM   pg_tables
WHERE  schemaname = 'public';
