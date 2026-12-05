#!/bin/sh
# The Dune market (the seed's Market add-on): stocks the in-game Exchange with
# the CHOAM broker's sell orders from a price list, and can buy back players'
# cheap listings. It writes the game's exchange tables directly, as the
# self-hosting console's Market Bot it is modelled on does (RedBlink, MIT); the
# game has no command for it.
#
#   market.sh idle                 wait, for the seed's trigger to exec into
#   market.sh loop                 restock (and buy back) every few minutes
#   market.sh restock | buyback    once, now
#   market.sh clear <exchange>     take the market's listings off an exchange
#   market.sh stock <exchange> <template> <grade> <price> <stacks>
#
# Reaches the database as postgres, with the PG* variables the container is
# given. One run at a time: a second waits up to 10 seconds for the first.
set -u
cd /ygg || exit 1

# psql with its notices (what a run did) shown plainly, keeping its exit status.
sql() {
	out=$(psql -X -q -v ON_ERROR_STOP=1 "$@" 2>&1)
	rc=$?
	printf '%s\n' "$out" | sed -e 's/^psql:[^ ]* NOTICE:  //' -e 's/^psql:[^ ]* ERROR:  /error: /' \
		-e 's/^NOTICE:  //' -e 's/^ERROR:  /error: /' -e '/^CONTEXT:  /d' -e '/^$/d'
	return $rc
}

locked() {
	tries=0
	until mkdir /tmp/market.lock 2>/dev/null; do
		tries=$((tries + 1))
		if [ "$tries" -ge 10 ]; then
			echo "another market run is still going; try again in a minute"
			return 1
		fi
		sleep 1
	done
	trap 'rmdir /tmp/market.lock 2>/dev/null' EXIT INT TERM
	sql -f market-setup.sql >/dev/null || { echo "error: could not set up the market's tables"; return 1; }
	"$@"
	status=$?
	rmdir /tmp/market.lock 2>/dev/null
	trap - EXIT INT TERM
	return $status
}

restock() { sql -f market-restock.sql; }
buyback() { sql -f market-buyback.sql; }

case "${1:-}" in
restock | buyback)
	locked "$1"
	;;
clear)
	locked sql -v mode=clear -v exchange="${2:?exchange}" -v template= -v grade=0 -v price=0 -v stacks=0 -f market-stock.sql
	;;
stock)
	locked sql -v mode=stock -v exchange="${2:?exchange}" -v template="${3:?template}" -v grade="${4:?grade}" \
		-v price="${5:?price}" -v stacks="${6:?stacks}" -f market-stock.sql
	;;
idle)
	# The seed's market trigger (scripts/market.star) runs restock and buyback
	# through this container on schedule since 0.22.0; it only has to be here.
	rmdir /tmp/market.lock 2>/dev/null
	while :; do sleep 3600; done
	;;
loop)
	rmdir /tmp/market.lock 2>/dev/null
	# Wait for the game's schema: db-init has run, but the first start of a
	# battlegroup may still be filling it.
	until psql -X -qAt -c "select 1 from dune.dune_exchanges limit 1" >/dev/null 2>&1; do
		echo "waiting for the game's database"
		sleep 30
	done
	while :; do
		auto=$(psql -X -qAt -c "select auto from ygg.market_config where id = 1" 2>/dev/null)
		if [ "$auto" != f ]; then
			locked restock
			locked buyback
		fi
		minutes=$(psql -X -qAt -c "select interval_minutes from ygg.market_config where id = 1" 2>/dev/null)
		case "$minutes" in '' | *[!0-9]*) minutes=15 ;; esac
		[ "$minutes" -ge 1 ] || minutes=15
		sleep $((minutes * 60))
	done
	;;
*)
	echo "usage: market.sh idle | loop | restock | buyback | clear <exchange> | stock <exchange> <template> <grade> <price> <stacks>" >&2
	exit 2
	;;
esac
