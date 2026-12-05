-- Buys players' listings priced at or below the buyback percentage of the
-- market's own price for the item, cheapest first, up to the most a run buys,
-- on the exchanges the market serves. Off while the percentage is 0. An item
-- not in the price list is never bought; a grade the list lacks is priced at
-- the nearest grade below it (the lowest it has, past that).
--
-- A purchase is the reference market bot's: the seller is paid with a "take
-- Solari" order the game shows them to collect (completion type 4, never
-- expiring, so the game's expiry cannot eat an uncollected payment), the
-- seller's account is debited, and the listing and its item go. Run by
-- market.sh in one transaction.
\set ON_ERROR_STOP on
BEGIN;
DO $$
DECLARE
    c ygg.market_config;
    v_owner bigint;
    r record;
    v_payment bigint;
    v_bought integer := 0;
    v_units bigint := 0;
    v_solari bigint := 0;
    v_result text;
BEGIN
    SELECT * INTO c FROM ygg.market_config WHERE id = 1;
    IF c.buyback_percent <= 0 THEN
        UPDATE ygg.market_state SET buyback_result = 'off' WHERE id = 1;
        RAISE NOTICE 'buyback: off (set a buyback percentage in Market settings)';
        RETURN;
    END IF;
    v_owner := ygg.market_seller();
    FOR r IN
        SELECT o.id, o.exchange_id, o.access_point_id, o.owner_id AS seller, o.template_id, o.item_price, o.item_id,
               GREATEST(COALESCE(i.stack_size, 0), COALESCE(s.initial_stack_size, 0)) AS stack
        FROM dune.dune_exchange_orders o
        JOIN dune.dune_exchange_sell_orders s ON s.order_id = o.id
        LEFT JOIN dune.items i ON i.id = o.item_id
        JOIN LATERAL (
            SELECT p.price FROM ygg.market_plan p
            WHERE p.template_id = o.template_id
            ORDER BY (p.quality_level <= GREATEST(COALESCE(o.quality_level, 0), COALESCE(i.quality_level, 0))) DESC,
                     CASE WHEN p.quality_level <= GREATEST(COALESCE(o.quality_level, 0), COALESCE(i.quality_level, 0))
                          THEN -p.quality_level ELSE p.quality_level END
            LIMIT 1
        ) p ON true
        WHERE o.exchange_id IN (SELECT exchange_id FROM ygg.market_exchanges())
          AND NOT COALESCE(o.is_npc_order, false)
          AND o.owner_id IS DISTINCT FROM v_owner
          AND o.item_price > 0
          AND GREATEST(COALESCE(i.stack_size, 0), COALESCE(s.initial_stack_size, 0)) > 0
          AND o.item_price * 100 <= ygg.market_price(p.price * c.price_multiplier) * c.buyback_percent
        ORDER BY o.item_price, o.id
        LIMIT c.buyback_max
        FOR UPDATE OF o, s SKIP LOCKED
    LOOP
        INSERT INTO dune.dune_exchange_orders (exchange_id, access_point_id, owner_id, template_id, expiration_time,
            durability_cur, durability_max, item_price, category_mask, category_depth, is_npc_order)
        VALUES (r.exchange_id, r.access_point_id, r.seller, r.template_id, 999999999, 1.0, 1.0, r.item_price, 0, 0, false)
        RETURNING id INTO v_payment;
        INSERT INTO dune.dune_exchange_fulfilled_orders (order_id, source_order_id, completion_type, stack_size, original_order_id)
        VALUES (v_payment, NULL, 4, r.stack, r.id);
        UPDATE dune.dune_exchange_users SET solari_balance = solari_balance - r.item_price * r.stack WHERE owner_id = v_owner;
        DELETE FROM dune.dune_exchange_sell_orders WHERE order_id = r.id;
        DELETE FROM dune.dune_exchange_orders WHERE id = r.id;
        IF r.item_id IS NOT NULL THEN
            DELETE FROM dune.items WHERE id = r.item_id;
        END IF;
        v_bought := v_bought + 1;
        v_units := v_units + r.stack;
        v_solari := v_solari + r.item_price * r.stack;
    END LOOP;
    v_result := format('bought %s listings (%s items) for %s Solari at up to %s%% of the market price',
        v_bought, v_units, v_solari, c.buyback_percent);
    UPDATE ygg.market_state SET bought_at = now(), buyback_result = v_result WHERE id = 1;
    RAISE NOTICE 'buyback: %', v_result;
END $$;
COMMIT;
