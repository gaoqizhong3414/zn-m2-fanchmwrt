#!/bin/sh
# Clean up sing-box auto_redirect leftovers after HomeProxy is stopped.
#
# HomeProxy runs sing-box with TUN auto_redirect.  When sing-box handles
# SIGTERM itself it removes its nftables table, fw4 include and policy rules.
# If procd has to SIGKILL it (or it crashes), the inet "sing-box" nft table
# stays in the kernel and keeps redirecting LAN / router traffic to a local
# proxy port that no longer has a listener, so the whole network appears down
# until reboot.  This script removes those leftovers.

NFT_TABLE="sing-box"
NFT_FILE="/etc/nftables.d/0-${NFT_TABLE}-auto-redirect.nft"

# Wait for procd to finish terminating sing-box, including a possible SIGKILL.
i=0
while pidof sing-box >/dev/null 2>&1 && [ "$i" -lt 10 ]; do
	i=$((i + 1))
	sleep 1
done

# Never tear down rules of a live sing-box process.
pidof sing-box >/dev/null 2>&1 && exit 0

if command -v nft >/dev/null 2>&1; then
	nft delete table inet "$NFT_TABLE" 2>/dev/null || true
fi

rm -f "$NFT_FILE"

cleanup_family() {
	local fam="$1" loop table routes line
	case "$fam" in
	4) loop='127\.0\.0\.1' ;;
	6) loop='::1' ;;
	esac

	ip -"$fam" rule show 2>/dev/null | while IFS= read -r line; do
		printf '%s\n' "$line" | grep -Eq '^1:[[:space:]]' || continue
		table="$(printf '%s\n' "$line" | sed -n 's/.*lookup \([0-9][0-9]*\).*/\1/p')"
		[ -n "$table" ] || continue

		routes="$(ip -"$fam" route show table "$table" 2>/dev/null)"
		# Only touch rules whose table exists and holds just loopback routes.
		[ -n "$routes" ] || continue
		if printf '%s\n' "$routes" | grep -Eqv "^(local )?${loop}([[:space:]]|/)"; then
			continue
		fi

		ip -"$fam" rule del priority 1 lookup "$table" 2>/dev/null || true
		ip -"$fam" route flush table "$table" 2>/dev/null || true
	done
}

if command -v ip >/dev/null 2>&1; then
	cleanup_family 4
	cleanup_family 6
fi

exit 0
