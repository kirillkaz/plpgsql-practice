-- DROP FUNCTION public.get_order_price(uuid);

CREATE OR REPLACE FUNCTION public.get_order_price(order_id uuid)
 RETURNS numeric
 LANGUAGE plpgsql
AS $function$
DECLARE
    total NUMERIC(10, 2);
BEGIN
    SELECT COALESCE(SUM(oi.quantity * p.price), 0)
    INTO total
    FROM order_items oi
    JOIN products p ON p.id = oi.product_id
    WHERE oi.order_id = get_order_price.order_id;

    RETURN total;
END;
$function$
;
