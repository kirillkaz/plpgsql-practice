-- DROP PROCEDURE public.get_store_report(in uuid, out jsonb);

CREATE OR REPLACE PROCEDURE public.get_store_report(IN store_id uuid, OUT report jsonb)
 LANGUAGE plpgsql
AS $procedure$
BEGIN
	-- Проверка существования магазина
    IF NOT EXISTS ( SELECT 1 FROM stores WHERE id = get_store_report.store_id) THEN
        RAISE EXCEPTION 'Магазин с id % не найден', get_store_report.store_id;
    END IF;

    SELECT jsonb_build_object(
        'store_id',
        s.id,

        'store_name',
        s.name,

        'total_orders',
        (
            SELECT COUNT(*)
            FROM orders o
            WHERE o.store_id = s.id
        ),

        'total_sales',
        (
            SELECT COALESCE(SUM(oi.quantity * p.price), 0)
            FROM orders o
            JOIN order_items oi ON oi.order_id = o.id
            JOIN products p ON p.id = oi.product_id
            WHERE o.store_id = s.id
              AND o.status = 'completed'
        ),

        'most_popular_product',
        (
            SELECT jsonb_build_object(
                'product_id', popular.product_id,
                'product_name', popular.product_name,
                'quantity', popular.total_quantity
            )
            FROM (
                SELECT
                    p.id AS product_id,
                    p.name AS product_name,
                    SUM(oi.quantity) AS total_quantity
                FROM orders o
                JOIN order_items oi ON oi.order_id = o.id
                JOIN products p ON p.id = oi.product_id
                WHERE o.store_id = s.id
                  AND o.status = 'completed'
                GROUP BY p.id, p.name
                ORDER BY total_quantity DESC, p.id
                LIMIT 1
            ) popular
        ),

        'top_customers',
        COALESCE(
            (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'customer_id', tc.customer_id,
                        'customer_name', tc.customer_name,
                        'total_spent', tc.total_spent
                    )
                    ORDER BY tc.total_spent DESC
                )
                FROM (
                    SELECT
                        c.id AS customer_id,
                        c.name AS customer_name,
                        SUM(oi.quantity * p.price) AS total_spent
                    FROM orders o
                    JOIN customers c ON c.id = o.customer_id
                    JOIN order_items oi ON oi.order_id = o.id
                    JOIN products p ON p.id = oi.product_id
                    WHERE o.store_id = s.id
                      AND o.status = 'completed'
                    GROUP BY c.id, c.name
                    ORDER BY total_spent DESC, c.id
                    LIMIT 5
                ) tc
            ),
            '[]'::JSONB
        )
    )
    INTO get_store_report.report
    FROM stores s
    WHERE s.id = get_store_report.store_id;
END;
$procedure$
;
