-- 1. ENVIRONMENT SETUP

    USE ROLE SYSADMIN;
    
    CREATE DATABASE COMMERCIAL_PERFORMANCE;
    CREATE SCHEMA OLIST_BRZ;

--2. DATA PREPARATION

    --Product category summary (replace Spanish category names with English categories)

        CREATE OR REPLACE TABLE product_summary AS
            SELECT 
                p.product_id,
                c.product_category_name,
                c.product_category_name_english AS product_category_name_eng,
                p.product_weight_g
            FROM products p
            LEFT JOIN category_name_english c
                ON p.product_category_name = c.product_category_name;

    --check for missing categories 
        SELECT
            *
        FROM products
        WHERE product_category_name IS NULL;
    
        --unknown category mapping
        CREATE OR REPLACE TABLE product_summary AS
            SELECT
                product_id,
                COALESCE(INITCAP(REPLACE(product_category_name_eng, '_', ' ')), 'Unknown') AS product_category_name,
                product_weight_g
            FROM product_summary;


--3. GRAIN ANALYSIS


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

        

    --PAYMENTS: 
    
        SELECT
            COUNT(*) AS payment_rows,
            COUNT(DISTINCT order_id) AS distinct_orders
        FROM payments;
        --99440 orders, 103886 payments
        -- 1) one less order here compared to ORDERS table
        -- 2) multiple payments per order


--4 REFERENTIAL INTEGRITY CHECKS

    --Orders without Order Items
        SELECT
            o.order_status,
            COUNT(*) AS order_count
        FROM orders o
        LEFT JOIN order_items oi
            ON o.order_id = oi.order_id
        WHERE oi.order_id IS NULL
        GROUP BY o.order_status;
        -- 775 orders that never generated sales transactions (603 unavailable, 164 cancelled, 1 shipped, 5 created, 2 invoiced)

    --Orders without payments
        SELECT
            o.*,
            p.*
        FROM orders o
        LEFT JOIN payments p
            ON o.order_id = p.order_id
        WHERE p.order_id IS NULL;

        --check if order has order items
            SELECT * 
            FROM order_items
            WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';
            --three of the same items ordered
        
        -- check if review done for the order
            SELECT *
            FROM reviews
            WHERE order_id = 'bfbd0f9bdef84302105ad712db648a6c';
            --review made - says product not delivered
            -- data validation exception, will include as only one row
            
        
--5. REVIEW ANALYSIS

    --multiple reviews per order
        
        SELECT
            order_id,
            COUNT(*) AS reviews_per_order
        FROM reviews
        GROUP BY order_id
        HAVING COUNT(*) > 1
        ORDER BY 2;
        -- 547 orders had more than one review

    --investigate sample orders
        SELECT *
        FROM reviews
        WHERE order_id IN('27dc874d0fc1a19c74ec77ca706be968', '8ab698a9cb0d97ba97d4626a7534273e', 'b48681f5e795989ee7e78953269720e2')
        ORDER BY order_id;
        -- different reviews for the same order, some with different review scores, comments, creation dates
        
    
    --review id validation
        SELECT 
            COUNT (*) AS total_rows,
            Count(DISTINCT review_id) AS distinct_reviews
        FROM reviews;
        -- 98410 distinct reviews with 99224 rows
        --multiple reviews per review id
        
    --duplicate review ids
        SELECT
            review_id,
            COUNT(*) AS reviews_per_id
        FROM reviews
        GROUP BY review_id
        HAVING COUNT(*) > 1
        ORDER BY 2;

    --investigate sample reviews
        SELECT *
        FROM reviews
        WHERE review_id IN('27dc874d0fc1a19c74ec77ca706be968', '8ab698a9cb0d97ba97d4626a7534273e', 'b48681f5e795989ee7e78953269720e2')
        ORDER BY order_id;
        -- different review scores for same order, different review dates, same review across different orders
    
    -- create aggregated review summary - so one avg review score per order to join onto orders table
        CREATE TABLE review_summary AS 
            SELECT
                order_id,
                AVG(review_score) AS review_score,
                COUNT(*) as review_count
            FROM reviews
            GROUP BY order_id;

    -- validate review summary grain
        SELECT
            COUNT(*) AS total_rows,
        COUNT(DISTINCT order_id) AS distinct_orders
        FROM review_summary;


--6. PAYMENT ANALYSIS

    --multiple payments per order
            SELECT
                order_id,
                COUNT(*) AS payments_per_order
            FROM payments
            GROUP BY order_id
            HAVING COUNT(*) > 1
            ORDER BY payments_per_order DESC;
            --2961 orders have more than one payment
        
    -- investigate sample orders 
        SELECT *
        FROM payments
        WHERE order_id IN (
                        'fa65dad1b0e818e3ccc5cb0e39231352',
                        'ccf804e764ed5650cd8759557269dc13',
                        '285c2e15bebd4ac83635ccc563dc71f4',
                        '895ab968e7bb0d5659d16cd74cd1650c',
                        'ee9ca989fc93ba09a6eddc250ce01742',
                        'fedcd9f7ccdc8cba3a18defedd1a5547'
                    )
        ORDER BY order_id, payment_sequential;
        -- majority of these multiple payments are made with vouchers
        

--7. DIMENSION VALIDATION

    --CUSTOMERS:
    SELECT
        COUNT(*),
        COUNT(DISTINCT customer_id)
    FROM customers;
    --unique

    --PRODUCTS:
    SELECT
        COUNT(*),
        COUNT(DISTINCT product_id)
    FROM product_summary;
    --unique

    --SELLERS:
    SELECT
        COUNT(*),
        COUNT(DISTINCT seller_id)
    FROM sellers;
    --unique

    

--DATE VALIDATION

    --delivery before purchase
    
        SELECT 
            *
        FROM orders
        WHERE order_delivered_customer_date < order_purchase_timestamp;
        -- 0 rows

    --estimated delivery before purchase
    
        SELECT *
        FROM orders
        WHERE order_estimated_delivery_date < order_purchase_timestamp;
        --no rows where estimated delivery date is before purchase date.
        

--9. REVENUE INFLATION TESTING

    --baseline revenue
    
        SELECT 
            SUM(price)
        FROM order_items;
        --13591643.70

    --revenue after orders join
    
        SELECT
            SUM(price)
        FROM orders o
        JOIN order_items oi 
            ON o.order_id = oi.order_id;

    --revenue after review summary join
        SELECT
            SUM(price)
        FROM orders o
        JOIN order_items oi
            ON o.order_id = oi.order_id
        LEFT JOIN review_summary r
            ON o.order_id = r.order_id;



--10. FACT TABLE CONSTRUCTION 
    CREATE TABLE fact_sales as
        SELECT 
            o.order_id,
            o.customer_id,
            o.order_status,
            o.order_purchase_timestamp,
            o.order_approved_at,
            o.order_delivered_carrier_date,
            o.order_delivered_customer_date,
            o.order_estimated_delivery_date,
            DATEDIFF(day, order_purchase_timestamp, order_delivered_customer_date) AS delivery_days,
            DATEDIFF(day, order_estimated_delivery_date, order_delivered_customer_date) AS delay_days,
            CASE
                WHEN order_delivered_customer_date > order_estimated_delivery_date THEN 'Late'
                ELSE 'On Time'
            END AS delivery_status,
            oi.order_item_id,
            oi.product_id,
            oi.seller_id,
            oi.price as revenue,
            oi.freight_value,
            r.review_score AS order_review_score
        FROM orders o
        JOIN order_items oi
            ON o.order_id = oi.order_id
        LEFT JOIN review_summary r
            ON o.order_id = r.order_id;
    
    
