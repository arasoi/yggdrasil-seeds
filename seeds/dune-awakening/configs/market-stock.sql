-- Lists stacks of one price list item by hand on one exchange, at a price of
-- the operator's choosing (0 for the market's own), or takes the market's
-- listings off it. psql variables: exchange, and for a stock template, grade,
-- price and stacks. Listings stocked here are left alone by a restock; a clear
-- takes them off too. Run by market.sh in one transaction.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('ygg.exchange', :'exchange', true),
       set_config('ygg.template', :'template', true),
       set_config('ygg.grade', :'grade', true),
       set_config('ygg.price', :'price', true),
       set_config('ygg.stacks', :'stacks', true),
       set_config('ygg.mode', :'mode', true) \g /dev/null
DO $$
DECLARE
    c ygg.market_config;
    v_owner bigint := ygg.market_seller();
    v_exchange bigint;
    v_access_point bigint;
    v_template text := current_setting('ygg.template');
    v_grade bigint;
    v_price bigint;
    v_stacks integer;
    v_listed integer;
BEGIN
    SELECT * INTO c FROM ygg.market_config WHERE id = 1;
    SELECT e.id, (SELECT a.id FROM dune.dune_exchange_accesspoints a WHERE a.exchange_id = e.id ORDER BY a.id LIMIT 1)
    INTO v_exchange, v_access_point
    FROM dune.dune_exchanges e WHERE e.exchange_name = current_setting('ygg.exchange');
    IF v_exchange IS NULL THEN
        RAISE EXCEPTION 'no exchange named %', current_setting('ygg.exchange');
    END IF;
    IF current_setting('ygg.mode') = 'clear' THEN
        RAISE NOTICE 'clear: % listings taken off %', ygg.market_unlist(v_exchange, v_owner, NULL), current_setting('ygg.exchange');
        RETURN;
    END IF;
    IF v_access_point IS NULL THEN
        RAISE EXCEPTION '% has no terminal yet: a player opening one makes it', current_setting('ygg.exchange');
    END IF;
    v_grade := current_setting('ygg.grade')::bigint;
    v_stacks := current_setting('ygg.stacks')::integer;
    -- An item may be named by its template id or by its name in game.
    IF NOT EXISTS (SELECT 1 FROM ygg.market_plan WHERE template_id = v_template AND quality_level = v_grade) THEN
        SELECT template_id INTO v_template FROM ygg.market_plan
        WHERE lower(name) = lower(btrim(v_template)) AND quality_level = v_grade
        ORDER BY kind <> 'equippable', template_id LIMIT 1;
        IF v_template IS NULL THEN
            RAISE EXCEPTION '% at grade % is not in the price list', current_setting('ygg.template'), v_grade;
        END IF;
    END IF;
    v_price := NULLIF(current_setting('ygg.price')::bigint, 0);
    IF v_stacks < 1 OR v_stacks > 100 THEN
        RAISE EXCEPTION 'stacks must be from 1 to 100';
    END IF;
    IF v_price IS NULL THEN
        SELECT ygg.market_price(p.price * c.price_multiplier) INTO v_price
        FROM ygg.market_plan p WHERE p.template_id = v_template AND p.quality_level = v_grade;
    END IF;
    INSERT INTO ygg.market_manual (order_id)
    SELECT ygg.market_list(v_exchange, v_access_point, v_owner, v_template, v_grade, v_price, v_stacks);
    GET DIAGNOSTICS v_listed = ROW_COUNT;
    INSERT INTO dune.dune_exchange_categories_hash (id, hash) VALUES (1, 0) ON CONFLICT (id) DO UPDATE SET hash = 0;
    RAISE NOTICE 'stock: % stacks of % (grade %) listed on % at % Solari each',
        v_listed, (SELECT name FROM ygg.market_plan WHERE template_id = v_template AND quality_level = v_grade),
        v_grade, current_setting('ygg.exchange'), v_price;
END $$;
COMMIT;
