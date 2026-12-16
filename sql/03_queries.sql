-- 1. Какие 10 покупок имеют наибольшую стоимость?

SELECT
    invoice_no,
    customer_id,
    country_name,
    invoiced_at,
    net_amount
FROM v_invoice_totals
WHERE is_credit = FALSE
ORDER BY net_amount DESC
LIMIT 10;


-- 2. Как изменяется выручка по месяцам?

SELECT
    DATE_TRUNC('month', invoiced_at)::DATE AS month,
    COUNT(*) FILTER (WHERE NOT is_credit) AS sales_count,
    ROUND(SUM(gross_amount), 2) AS gross_revenue,
    ROUND(SUM(credit_amount), 2) AS cancellations,
    ROUND(SUM(net_amount), 2) AS net_revenue
FROM v_invoice_totals
GROUP BY DATE_TRUNC('month', invoiced_at)
ORDER BY month;


-- 3. Какие зарубежные рынки приносят больше всего выручки?

SELECT
    c.country_name,
    COUNT(DISTINCT i.invoice_no) AS documents_count,
    ROUND(SUM(l.line_amount), 2) AS net_revenue
FROM invoices i
JOIN countries c
    ON i.country_id = c.country_id
JOIN invoice_lines l
    ON i.invoice_no = l.invoice_no
WHERE c.country_name NOT IN ('United Kingdom', 'Unspecified')
GROUP BY c.country_name
ORDER BY net_revenue DESC
LIMIT 10;


-- 4. Какие товары проданы в наибольшем количестве?

SELECT
    p.stock_code,
    p.product_name,
    SUM(l.quantity) AS units_sold,
    ROUND(SUM(l.line_amount), 2) AS revenue
FROM products p
JOIN invoice_lines l
    ON p.stock_code = l.stock_code
WHERE l.quantity > 0
GROUP BY p.stock_code, p.product_name
ORDER BY units_sold DESC
LIMIT 10;


-- 5. Какие клиенты не имеют документов продажи?

SELECT
    c.customer_id
FROM customers c
LEFT JOIN invoices i
    ON c.customer_id = i.customer_id
    AND i.is_credit = FALSE
WHERE i.invoice_no IS NULL
ORDER BY c.customer_id;


-- 6. Какие покупатели совершили не менее 10 покупок?

SELECT
    customer_id,
    COUNT(*) AS orders_count,
    ROUND(SUM(gross_amount), 2) AS total_spent,
    ROUND(AVG(gross_amount), 2) AS average_check
FROM v_invoice_totals
WHERE customer_id IS NOT NULL
    AND is_credit = FALSE
GROUP BY customer_id
HAVING COUNT(*) >= 10
ORDER BY total_spent DESC;


-- 7. Какие чеки превышают среднюю стоимость покупки?

SELECT
    invoice_no,
    customer_id,
    country_name,
    gross_amount
FROM v_invoice_totals
WHERE is_credit = FALSE
    AND gross_amount > (
        SELECT AVG(gross_amount)
        FROM v_invoice_totals
        WHERE is_credit = FALSE
    )
ORDER BY gross_amount DESC;


-- 8. Как накапливалась выручка магазина по месяцам?

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', invoiced_at)::DATE AS month,
        SUM(net_amount) AS revenue
    FROM v_invoice_totals
    GROUP BY DATE_TRUNC('month', invoiced_at)
)

SELECT
    month,
    ROUND(revenue, 2) AS monthly_revenue,
    ROUND(
        SUM(revenue) OVER (ORDER BY month), 2
    ) AS cumulative_revenue
FROM monthly_sales
ORDER BY month;


-- 9. Какие три товара лидируют по выручке в каждой стране?

WITH product_sales AS (
    SELECT
        c.country_name,
        p.stock_code,
        p.product_name,
        SUM(l.line_amount) AS revenue
    FROM invoice_lines l
    JOIN products p
        ON l.stock_code = p.stock_code
    JOIN invoices i
        ON l.invoice_no = i.invoice_no
    JOIN countries c
        ON i.country_id = c.country_id
    WHERE l.quantity > 0
    GROUP BY c.country_name, p.stock_code, p.product_name
),

ranked_products AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY country_name
            ORDER BY revenue DESC, stock_code
        ) AS position
    FROM product_sales
)

SELECT
    country_name,
    product_name,
    ROUND(revenue, 2) AS revenue,
    position
FROM ranked_products
WHERE position <= 3
ORDER BY country_name, position;


-- 10. Какая доля покупателей совершает повторные покупки?

WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(*) AS orders_count
    FROM invoices
    WHERE customer_id IS NOT NULL
        AND is_credit = FALSE
    GROUP BY customer_id
)

SELECT
    COUNT(*) AS total_customers,
    COUNT(*) FILTER (
        WHERE orders_count > 1
    ) AS repeat_customers,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE orders_count > 1)
        / COUNT(*), 2
    ) AS repeat_rate
FROM customer_orders;


-- 11. В каких странах наиболее высока доля отмен по сумме?

SELECT
    country_name,
    COUNT(*) FILTER (WHERE NOT is_credit) AS sales_count,
    ROUND(SUM(gross_amount), 2) AS gross_revenue,
    ROUND(SUM(credit_amount), 2) AS cancellations,
    ROUND(
        100 * SUM(credit_amount)
        / NULLIF(SUM(gross_amount), 0), 2
    ) AS cancellation_rate
FROM v_invoice_totals
GROUP BY country_name
HAVING COUNT(*) FILTER (WHERE NOT is_credit) >= 100
ORDER BY cancellation_rate DESC;


-- 12. Насколько средний чек отличается от медианного?

SELECT
    COUNT(*) AS sales_count,
    ROUND(AVG(gross_amount), 2) AS average_check,
    ROUND(
        PERCENTILE_CONT(0.5)
        WITHIN GROUP (ORDER BY gross_amount)::NUMERIC, 2
    ) AS median_check,
    ROUND(MIN(gross_amount), 2) AS min_check,
    ROUND(MAX(gross_amount), 2) AS max_check
FROM v_invoice_totals
WHERE is_credit = FALSE;