-- DROP FUNCTION public.get_order_report(uuid);

CREATE OR REPLACE FUNCTION public.get_order_report(order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_report JSONB;
BEGIN
    IF NOT EXISTS ( SELECT 1 FROM orders WHERE id = get_order_report.order_id ) THEN
        RAISE EXCEPTION 'Заказ с id % не найден', get_order_report.order_id;
    END IF;

    SELECT jsonb_build_object(
        'order_id',
        o.id,

        'customer_name',
        c.name,

        'store_name',
        s.name,

        'total',
        get_order_price(o.id),

        'status',
        o.status,

        'products',
        COALESCE(
            (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'product_id', p.id,
                        'product_name', p.name,
                        'quantity', oi.quantity,
                        'unit_price', p.price,
                        'total_price', oi.quantity * p.price
                    )
                    ORDER BY p.name
                )
                FROM order_items oi
                JOIN products p
                    ON p.id = oi.product_id
                WHERE oi.order_id = o.id
            ),
            '[]'::JSONB
        )
    )
    INTO v_report
    FROM orders o
    JOIN customers c
        ON c.id = o.customer_id
    JOIN stores s
        ON s.id = o.store_id
    WHERE o.id = get_order_report.order_id;

    RETURN v_report;
END;
$function$
;
