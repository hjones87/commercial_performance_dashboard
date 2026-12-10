USE ROLE SYSADMIN;

CREATE DATABASE COMMERCIAL_PERFORMANCE;
CREATE SCHEMA OLIST_BRZ;

--Product category translation
CREATE TABLE product_summary AS
    SELECT 
        p.product_id,
        c.product_category_name_english AS product_category_name,
        p.product_weight_g
    FROM products p
    LEFT JOIN category_name_english c
        ON p.product_category_name = c.product_category_name;

---DATA VALIDATION AND GRANULARITY CHECKS

-- ORDERS: 

SELECT 
    COUNT (DISTINCT order_id),
    COUNT(*)
FROM orders;

--one row per customer order 
-- 99441 orders / 99441 rows

--ORDER_ITEMS:

SELECT 
    COUNT (DISTINCT order_id),
    COUNT(*)
FROM order_items;

-- one row per order item 
-- 98666 distinct orders - 775 cancelled and unavailable orders within ORDERS table have no order_items in ORDER_ITEMS - exclude cancelled and unavailable orders from JOIN
-- 112650 rows



--REVIEWS: 

SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT order_id) AS distinct_orders
FROM reviews;
--98673 orders, 99224 rows
--One row per review event
-

--find duplicate reviews per order and examine reviews
SELECT
    order_id,
    COUNT(*) AS reviews_per_order
FROM reviews
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY 2;
-- 547 orders had more than one review

SELECT *
FROM reviews
WHERE order_id IN('27dc874d0fc1a19c74ec77ca706be968', '8ab698a9cb0d97ba97d4626a7534273e', 'b48681f5e795989ee7e78953269720e2')
ORDER BY order_id;
-- different reviews for the same order, some with different review scores, comments, creation dates


--check if duplicate reviews per review id
SELECT 
    COUNT (*) AS total_rows,
    Count(DISTINCT review_id) AS distinct_reviews
FROm reviews;
-- 98410 distinct reviews with 99224 rows
--multiple reviews per review id

--find duplicate review ids and examine
SELECT
    review_id,
    COUNT(*) AS reviews_per_id
FROM reviews
GROUP BY review_id
HAVING COUNT(*) > 1
ORDER BY 2;

SELECT *
FROM reviews
WHERE review_id IN('27dc874d0fc1a19c74ec77ca706be968', '8ab698a9cb0d97ba97d4626a7534273e', 'b48681f5e795989ee7e78953269720e2')
ORDER BY order_id;

-- different review scores for same order, different review dates, same review across different orders
--   |
--   |
--   V
-- create aggregated review summary - so one avg review score per order to join onto orders table
CREATE TABLE review_summary AS 
    SELECT
        order_id,
        AVG(review_score) AS review_score,
        COUNT(*) as review_count
    FROM reviews
    GROUP BY order_id;

--PAYMENTS: one row per payment transaction 

SELECT
    COUNT(*) AS payment_rows,
    COUNT(DISTINCT order_id) AS distinct_orders
FROM payments;
--99440 orders, 103886 payments
-- 1) one less order here compared to ORDERS table
-- 2) multiple payments per order

--1) finding the null order with no payment record 
SELECT 
    o.*,
    p.*,
FROM orders o
LEFT JOIN payments p 
    ON o.order_id = p.order_id
WHERE p.order_id IS NULL;
-- order was delivered but no payment record

--check if order has order items
SELECT * 
FROM order_items
WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';
--three of the same items

-- check if review done for the order
SELECT *
FROM reviews
WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';
--review made - says product not delivered
-- data validation exception, will include as only one row

--2) check duplicate payments per order
SELECT
    order_id,
    COUNT(*) AS payments_per_order
FROM payments
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY payments_per_order DESC;
--2961 orders have more than one payment

-- examine orders with multiple payments 
SELECT *
FROM payments
WHERE order_id IN ('fa65dad1b0e818e3ccc5cb0e39231352', 'ccf804e764ed5650cd8759557269dc13', '285c2e15bebd4ac83635ccc563dc71f4', '895ab968e7bb0d5659d16cd74cd1650c','ee9ca989fc93ba09a6eddc250ce01742','fedcd9f7ccdc8cba3a18defedd1a5547')
ORDER BY order_id, payment_sequential;
-- majority of these multiple payments are made with vouchers


--check one row per order
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS distinct_orders
FROM review_summary;


SELECT *
FROM reviews r
JOIN orders o
    ON r.order_id = o.order_id
WHERE review_id IN ('e23230ec5f20c52dc6b9f7b26b791c4b', '9e0105eb18952aab3e7178ad7e41de62', '7c6ab3320d76d6d5170203e73d272e3d', 'b370661a9286b652f0ee547c13cb03d1')
ORDER BY review_id;

SELECT *
FROM orders
WHERE order_id IN ('c15337f7b22d68e4ea7e1c0a483041f7', '207fb26690b0cac4a3d8b36808b54833');


-- CREATE TABLE order_sales as
    SELECT 
        o.order_id,
        o.customer_id,
        o.order_status,
        o.order_purchase_timestamp,
        o.order_approved_at,
        o.order_delivered_carrier_date,
        o.order_delivered_customer_date,
        o.order_estimated_delivery_date,
        oi.order_item_id,
        oi.product_id,
        oi.seller_id,
        oi.shipping_limit_date,
        oi.price,
        oi.freight_value,
        -- r.review_id,
        -- r.review_score
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    WHERE oi.order_id IS NULL;
    -- LEFT JOIN reviews r
    --     ON o.order_id = r.order_id;
    
    
