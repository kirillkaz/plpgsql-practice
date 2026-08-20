-- DROP PROCEDURE public.create_order(uuid, uuid, _uuid, _int4);

CREATE OR REPLACE PROCEDURE public.create_order(IN customer_id uuid, IN store_id uuid, IN product_ids uuid[], IN quantities integer[])
 LANGUAGE plpgsql
AS $procedure$
DECLARE
    l_order_id UUID;
    l_product_id UUID;
    l_quantity INT;
    l_index INT;
    l_stock INT;
BEGIN
    -- Проверка существования клиента
    IF NOT EXISTS ( SELECT 1 FROM customers WHERE id = create_order.customer_id ) THEN
        RAISE EXCEPTION 'Клиент с id % не найден.', create_order.customer_id;
    END IF;

    -- Проверка существования магазина
    IF NOT EXISTS ( SELECT 1 FROM stores WHERE id = create_order.store_id ) THEN
        RAISE EXCEPTION 'Магазин с id % не найден.', create_order.store_id;
    END IF;

    -- Проверка соответствия длин массивов
    IF COALESCE(array_length(create_order.product_ids, 1), 0) = 0 THEN
        RAISE EXCEPTION 'Заказ должен содержать хотя бы один продукт.';
    END IF;

    IF COALESCE(array_length(create_order.product_ids, 1), 0) <> COALESCE(array_length(create_order.quantities, 1), 0) THEN
        RAISE EXCEPTION 'Количество product_ids и quantities должно совпадать.';
    END IF;

    -- Создание записи о заказе
    INSERT INTO 
		orders (customer_id, store_id)
    VALUES 
		(create_order.customer_id, create_order.store_id)
    RETURNING 
		id INTO l_order_id;

    -- Добавление товаров в заказ
    FOR 
		l_index IN 1..array_length(create_order.product_ids, 1)
    LOOP
        l_product_id := create_order.product_ids[l_index];
        l_quantity := create_order.quantities[l_index];

        IF l_quantity <= 0 THEN
            RAISE EXCEPTION 'Количество продукта % должно быть больше 0.', l_product_id;
        END IF;

        -- Проверка наличия товара на складе
        SELECT 
			quantity
        INTO 
			l_stock
        FROM 
			inventories i
        WHERE 
			i.store_id = create_order.store_id
			AND i.product_id = l_product_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Продукт % отсутствует на складе магазина %.', l_product_id, create_order.store_id;
        END IF;

        IF l_stock < l_quantity THEN
            RAISE EXCEPTION
                'Недостаточно товара %. Доступно: %, но запрошено: %.',
                l_product_id, l_stock, l_quantity;
        END IF;

        -- Добавление позиций заказа
        INSERT INTO order_items ( order_id, product_id, quantity )
        VALUES ( l_order_id, l_product_id, l_quantity );

        -- Уменьшение остатка на складе
        UPDATE 
			inventories i
        SET 
			quantity = quantity - l_quantity
        WHERE 
			i.store_id = create_order.store_id
			AND i.product_id = l_product_id;

    END LOOP;

    RAISE NOTICE 'Заказ успешно создан. ID: %', l_order_id;
END;
$procedure$
;
