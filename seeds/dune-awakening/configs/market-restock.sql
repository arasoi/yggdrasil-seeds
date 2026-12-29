-- Restocks every exchange the market serves to its price list: a listing the
-- price list no longer has, or at a price it no longer asks, is taken off,
-- and each item is listed again until it has as many stacks as it should. Only
-- what players bought (or the game expired) is listed again, so a restock
-- every few minutes touches a few rows. Listings stocked by hand are left
-- alone. Only a listing still on sale counts: a sold one keeps its order row,
-- with no sell order and no item, as the record the game keeps of the sale
-- until it purges it. Run by market.sh in one transaction.
\set ON_ERROR_STOP on
BEGIN;
TRUNCATE ygg.market_plan;
\copy ygg.market_plan (template_id, name, kind, stack_size, price, category_mask, category_depth, quality_level, listings, item_stats) FROM '/ygg/market-plan.csv' WITH (FORMAT csv, HEADER true)
DO $$
DECLARE
    c ygg.market_config;
    v_owner bigint := ygg.market_seller();
    ex record;
    r record;
    v_removed integer := 0;
    v_added integer := 0;
    v_served text[] := '{}';
    v_waiting text[] := '{}';
    v_result text;
BEGIN
    SELECT * INTO c FROM ygg.market_config WHERE id = 1;
    CREATE TEMP TABLE market_want ON COMMIT DROP AS
        SELECT template_id, quality_level, ygg.market_price(price * c.price_multiplier) AS price,
               CASE WHEN c.stacks > 0 THEN c.stacks ELSE listings END AS stacks
        FROM ygg.market_plan;
    FOR ex IN SELECT * FROM ygg.market_exchanges() LOOP
        IF ex.access_point_id IS NULL THEN
            v_waiting := v_waiting || ex.exchange_name;
            CONTINUE;
        END IF;
        v_served := v_served || ex.exchange_name;
        -- Off: a listing of the seller's no longer wanted at its price, and
        -- any beyond the stacks wanted of an item.
        v_removed := v_removed + ygg.market_unlist(ex.exchange_id, v_owner, ARRAY(
            SELECT id FROM (
                SELECT o.id, w.stacks,
                       row_number() OVER (PARTITION BY o.template_id, o.quality_level, w.price = o.item_price
                                          ORDER BY o.id) AS n,
                       w.price = o.item_price AS priced
                FROM dune.dune_exchange_orders o
                JOIN dune.dune_exchange_sell_orders s ON s.order_id = o.id
                LEFT JOIN market_want w ON w.template_id = o.template_id AND w.quality_level = o.quality_level
                WHERE o.exchange_id = ex.exchange_id AND o.owner_id = v_owner
                  AND NOT EXISTS (SELECT 1 FROM ygg.market_manual m WHERE m.order_id = o.id)
            ) x
            WHERE priced IS NOT TRUE OR n > stacks));
        -- On: what each item lacks.
        FOR r IN
            SELECT w.template_id, w.quality_level, w.price, w.stacks - COALESCE(h.have, 0) AS lacking
            FROM market_want w
            LEFT JOIN (
                SELECT o.template_id, o.quality_level, count(*) AS have
                FROM dune.dune_exchange_orders o
                JOIN dune.dune_exchange_sell_orders s ON s.order_id = o.id
                WHERE o.exchange_id = ex.exchange_id AND o.owner_id = v_owner
                  AND NOT EXISTS (SELECT 1 FROM ygg.market_manual m WHERE m.order_id = o.id)
                GROUP BY 1, 2
            ) h ON h.template_id = w.template_id AND h.quality_level = w.quality_level
            WHERE w.stacks > COALESCE(h.have, 0)
            ORDER BY w.template_id, w.quality_level
        LOOP
            PERFORM ygg.market_list(ex.exchange_id, ex.access_point_id, v_owner,
                r.template_id, r.quality_level, r.price, r.lacking::integer);
            v_added := v_added + r.lacking;
        END LOOP;
    END LOOP;
    -- New listings carry the price list's categories; zeroing the game's
    -- category hash has it check every listing's category again itself.
    IF v_added > 0 THEN
        INSERT INTO dune.dune_exchange_categories_hash (id, hash) VALUES (1, 0)
        ON CONFLICT (id) DO UPDATE SET hash = 0;
    END IF;
    IF cardinality(v_served) = 0 THEN
        v_result := 'nothing stocked: no exchange has a terminal yet (a player opening one makes it)';
    ELSE
        v_result := format('%s listed, %s taken off on %s', v_added, v_removed, array_to_string(v_served, ', '));
    END IF;
    IF cardinality(v_waiting) > 0 AND cardinality(v_served) > 0 THEN
        v_result := v_result || format('; waiting for a terminal: %s', array_to_string(v_waiting, ', '));
    END IF;
    UPDATE ygg.market_state SET restocked_at = now(), restock_result = v_result WHERE id = 1;
    RAISE NOTICE 'restock: %', v_result;
END $$;
COMMIT;
