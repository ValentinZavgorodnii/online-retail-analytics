CREATE TABLE countries (
    country_id SERIAL PRIMARY KEY,
    country_name VARCHAR(100) NOT NULL UNIQUE
);


CREATE TABLE customers (
    customer_id INTEGER PRIMARY KEY
);


CREATE TABLE products (
    stock_code VARCHAR(20) PRIMARY KEY,
    product_name TEXT
);


CREATE TABLE invoices (
    invoice_no VARCHAR(20) PRIMARY KEY,
    customer_id INTEGER REFERENCES customers(customer_id),
    country_id INTEGER NOT NULL REFERENCES countries(country_id),
    invoiced_at TIMESTAMP NOT NULL,
    is_credit BOOLEAN NOT NULL
);


CREATE TABLE invoice_lines (
    source_row_id INTEGER PRIMARY KEY,
    invoice_no VARCHAR(20) NOT NULL REFERENCES invoices(invoice_no),
    stock_code VARCHAR(20) NOT NULL REFERENCES products(stock_code),
    quantity INTEGER NOT NULL CHECK (quantity <> 0),
    unit_price NUMERIC(12, 4) NOT NULL CHECK (unit_price > 0),
    line_amount NUMERIC(18, 4)
        GENERATED ALWAYS AS (quantity * unit_price) STORED
);



CREATE OR REPLACE VIEW v_invoice_totals AS
SELECT
    i.invoice_no,
    i.customer_id,
    c.country_name,
    i.invoiced_at,
    i.is_credit,
    COUNT(*) AS line_count,
    SUM(ABS(l.quantity)) AS total_units,
    SUM(l.line_amount) AS net_amount,
    SUM(CASE WHEN l.quantity > 0
        THEN l.line_amount ELSE 0 END) AS gross_amount,
    SUM(CASE WHEN l.quantity < 0
        THEN ABS(l.line_amount) ELSE 0 END) AS credit_amount
FROM invoices i
JOIN countries c ON i.country_id = c.country_id
JOIN invoice_lines l ON i.invoice_no = l.invoice_no
GROUP BY i.invoice_no, c.country_name;