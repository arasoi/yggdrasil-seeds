-- The market's own tables, in a schema of their own (ygg) so the game's
-- migrations never meet them. Run by market.sh before anything else; every
-- statement is safe to repeat.
\set ON_ERROR_STOP on
CREATE SCHEMA IF NOT EXISTS ygg;

-- What the market does, one row, changed from the Tools tab (Market settings).
CREATE TABLE IF NOT EXISTS ygg.market_config (
    id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    auto boolean NOT NULL DEFAULT true,
    price_multiplier numeric NOT NULL DEFAULT 1,
    stacks integer NOT NULL DEFAULT 0,
    interval_minutes integer NOT NULL DEFAULT 15,
    buyback_percent integer NOT NULL DEFAULT 0,
    buyback_max integer NOT NULL DEFAULT 100,
    exchanges text NOT NULL DEFAULT ''
);
INSERT INTO ygg.market_config (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

-- The price list (market-plan.csv), loaded again at every restock.
CREATE TABLE IF NOT EXISTS ygg.market_plan (
    template_id text NOT NULL,
    name text NOT NULL,
    kind text NOT NULL,
    stack_size bigint NOT NULL,
    price numeric NOT NULL,
    category_mask integer NOT NULL,
    category_depth smallint NOT NULL,
    quality_level bigint NOT NULL,
    listings integer NOT NULL,
    item_stats text NOT NULL,
    PRIMARY KEY (template_id, quality_level)
);

-- Listings stocked by hand (Stock item), which a restock leaves alone.
CREATE TABLE IF NOT EXISTS ygg.market_manual (order_id bigint PRIMARY KEY);

-- What the last restock and buyback did, for the Tools tab.
CREATE TABLE IF NOT EXISTS ygg.market_state (
    id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    restocked_at timestamptz,
    restock_result text NOT NULL DEFAULT '',
    bought_at timestamptz,
    buyback_result text NOT NULL DEFAULT ''
);
INSERT INTO ygg.market_state (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

-- A listed price: the reference market bot's rounding, to 10 from 1,000, 100
-- from 10,000, 1,000 from 100,000 and 10,000 from 1,000,000.
CREATE OR REPLACE FUNCTION ygg.market_price(v numeric) RETURNS bigint
LANGUAGE sql IMMUTABLE AS $$
    SELECT GREATEST(1, (round(GREATEST(v, 1) / s) * s)::bigint)
    FROM (SELECT CASE WHEN v >= 1000000 THEN 10000 WHEN v >= 100000 THEN 1000
                      WHEN v >= 10000 THEN 100 WHEN v >= 1000 THEN 10 ELSE 1 END AS s) x
$$;

-- The market's seller: an actor of the game's own CHOAM broker class (Revy),
-- made once, with an exchange account holding more Solari than it can spend.
CREATE OR REPLACE FUNCTION ygg.market_seller() RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE
    v_owner bigint;
    v_balance bigint;
BEGIN
    SELECT id INTO v_owner FROM dune.actors WHERE class = 'Revy' ORDER BY id LIMIT 1;
    IF v_owner IS NULL THEN
        INSERT INTO dune.actors (class, serial, gas_attributes, properties, dimension_index, partition_id)
        VALUES ('Revy', 0, '{}', '{}', 0, (SELECT partition_id FROM dune.world_partition ORDER BY partition_id LIMIT 1))
        RETURNING id INTO v_owner;
    END IF;
    PERFORM dune.dune_exchange_get_user_id(v_owner);
    v_balance := COALESCE(dune.dune_exchange_retrieve_solari_balance(v_owner), 0);
    IF v_balance < 1000000000000 THEN
        PERFORM dune.dune_exchange_modify_user_solari_balance(v_owner, 9000000000000 - v_balance);
    END IF;
    RETURN v_owner;
END $$;

-- The exchanges the market serves: those named in its settings (all of them
-- when none are), with the first terminal each has. An exchange no player has
-- opened a terminal of yet has none, and is left out until one does.
CREATE OR REPLACE FUNCTION ygg.market_exchanges()
RETURNS TABLE (exchange_id bigint, exchange_name text, access_point_id bigint)
LANGUAGE sql STABLE AS $$
    SELECT e.id, e.exchange_name,
           (SELECT a.id FROM dune.dune_exchange_accesspoints a WHERE a.exchange_id = e.id ORDER BY a.id LIMIT 1)
    FROM dune.dune_exchanges e, ygg.market_config c
    WHERE c.id = 1
      AND (btrim(c.exchanges) = ''
           OR e.exchange_name = ANY (SELECT btrim(x) FROM unnest(string_to_array(c.exchanges, ',')) x))
$$;

-- An expiry for a new listing: the reference bot's, a week past the latest
-- player listing's on the game's own clock, and never past the 999999999 the
-- game reads as never. A listing the game expires is listed again at the next
-- restock.
CREATE OR REPLACE FUNCTION ygg.market_expiry() RETURNS bigint
LANGUAGE sql STABLE AS $$
    SELECT LEAST(COALESCE(MAX(expiration_time) + 604800, 999999999), 999999999)
    FROM dune.dune_exchange_orders WHERE expiration_time < 999999999
$$;

-- Lists n stacks of a price list row on an exchange as the market's seller,
-- returning the new order ids. Three rows each, as the game writes a sell
-- order: the item in the exchange's inventory, the order, and its sell order.
CREATE OR REPLACE FUNCTION ygg.market_list(in_exchange bigint, in_access_point bigint, in_owner bigint,
    in_template text, in_grade bigint, in_price bigint, in_count integer)
RETURNS SETOF bigint
LANGUAGE plpgsql AS $$
DECLARE
    p ygg.market_plan;
    v_inventory bigint := dune.get_exchange_inventory_id(in_exchange);
    v_position bigint;
    v_expiry bigint := ygg.market_expiry();
    v_item bigint;
    v_order bigint;
BEGIN
    SELECT * INTO p FROM ygg.market_plan WHERE template_id = in_template AND quality_level = in_grade;
    IF NOT FOUND THEN
        RAISE EXCEPTION '% at grade % is not in the price list', in_template, in_grade;
    END IF;
    SELECT COALESCE(MAX(position_index), -1) + 1 INTO v_position FROM dune.items WHERE inventory_id = v_inventory;
    FOR i IN 1..in_count LOOP
        INSERT INTO dune.items (inventory_id, stack_size, position_index, template_id, quality_level, stats)
        VALUES (v_inventory, p.stack_size, v_position, p.template_id, p.quality_level, p.item_stats::jsonb)
        RETURNING id INTO v_item;
        v_position := v_position + 1;
        INSERT INTO dune.dune_exchange_orders (exchange_id, access_point_id, owner_id, is_npc_order, expiration_time,
            template_id, durability_cur, durability_max, category_mask, category_depth, item_price, quality_level, item_id)
        VALUES (in_exchange, in_access_point, in_owner, true, v_expiry, p.template_id, 1.0, 1.0,
            p.category_mask, p.category_depth, in_price, p.quality_level, v_item)
        RETURNING id INTO v_order;
        INSERT INTO dune.dune_exchange_sell_orders (order_id, initial_stack_size, wear_normalized_price)
        VALUES (v_order, p.stack_size, in_price);
        RETURN NEXT v_order;
    END LOOP;
END $$;

-- Takes the market's listings off an exchange: those of in_orders, or every
-- one of the seller's when it is null. Players' listings are never touched.
CREATE OR REPLACE FUNCTION ygg.market_unlist(in_exchange bigint, in_owner bigint, in_orders bigint[])
RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
    v_ids bigint[];
    v_items bigint[];
BEGIN
    SELECT array_agg(o.id), array_agg(o.item_id) FILTER (WHERE o.item_id IS NOT NULL)
    INTO v_ids, v_items
    FROM dune.dune_exchange_orders o
    WHERE o.exchange_id = in_exchange AND o.owner_id = in_owner
      AND (in_orders IS NULL OR o.id = ANY (in_orders));
    IF v_ids IS NULL THEN
        RETURN 0;
    END IF;
    DELETE FROM dune.dune_exchange_sell_orders WHERE order_id = ANY (v_ids);
    DELETE FROM dune.dune_exchange_orders WHERE id = ANY (v_ids);
    IF v_items IS NOT NULL THEN
        DELETE FROM dune.items WHERE id = ANY (v_items);
    END IF;
    DELETE FROM ygg.market_manual WHERE order_id = ANY (v_ids);
    RETURN cardinality(v_ids);
END $$;
