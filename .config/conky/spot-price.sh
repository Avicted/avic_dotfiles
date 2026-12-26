#!/usr/bin/env bash
# Prints the electricity price block for conky's ${execpi}, from https://github.com/Avicted/spot-switch
# Prices are Finnish spot prices in c/kWh with VAT, without grid fees.
set -euo pipefail
export LC_ALL=C

spot_switch="$HOME/.local/bin/spot-switch"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/spot-switch/FI.txt"

# In the background, so that a slow network never freezes conky. spot-switch only downloads what is missing.
# Tomorrow's prices come at about 14:00.
{
	"$spot_switch" --area FI
	if [ "$(date +%-H)" -ge 14 ]; then
		"$spot_switch" cheapest --area FI --hours 1 --at "$(date -u -d 'tomorrow 12:00' +%FT%TZ)"
	fi
} >/dev/null 2>&1 </dev/null &

[ -r "$cache" ] || { echo "\${color2}\${goto 10}Power\${color3}\${goto 85}no prices yet"; exit; }

now="${SPOT_PRICE_NOW:-$(date +%s)}"
day="$(date -d "@$now" +%F)"
# Tonight is 18:00-03:00, so before 03:00 it is still the evening that began yesterday.
evening="$(date -d "@$((now - 3 * 3600))" +%F)"

gawk -v now="$now" -v today="$(date -d "$day 00:00" +%s)" -v tomorrow="$(date -d "$day 00:00 tomorrow" +%s)" \
	-v tonight="$(date -d "$evening 18:00" +%s)" -v tonight_end="$(date -d "$evening 03:00 tomorrow" +%s)" '
	function clock(moment) { return strftime("%H:%M", moment) }
	function cents(price) { return sprintf("%.1f", price / 1000) }
	function best_block(hours, from, to,    slots, i, j, total, best, best_at) {
		slots = hours * 4
		for (i = 1; i + slots - 1 <= ahead; i++) {
			if (start[i] < from || start[i] + slots * 900 > to) continue
			if (start[i + slots - 1] - start[i] != (slots - 1) * 900) continue
			total = 0
			for (j = i; j < i + slots; j++) total += price[j]
			if (!best_at || total < best) { best = total; best_at = start[i] }
		}
		return best_at ? clock(best_at) "  " cents(best / slots) : "-"
	}
	function print_best(name, from, to) {
		printf "\n${color2}${goto 10}%s${goto 85}2h ${color3}%s", name, best_block(2, from, to)
		printf "${color2}${goto 235}4h ${color3}%s", best_block(4, from, to)
	}
	NR == 1 { next }
	$1 <= now && now < $1 + 900 { current = $2; has_current = 1 }
	$1 >= today && $1 < tomorrow {
		sum += $2
		if (!count++ || $2 < low) { low = $2; low_at = $1 }
		if (count == 1 || $2 > high) { high = $2; high_at = $1 }
	}
	$1 + 900 > now { start[++ahead] = $1; price[ahead] = $2 }
	END {
		if (!has_current) {
			print "${color2}${goto 10}Power${color3}${goto 85}no price for now"
			exit
		}
		average = sum / count
		colour = current >= 20000 ? "color5" : current > average ? "color4" : "color3"
		label = "${color2}${goto 10}%s${goto 85}${color3}"
		right = "${color2}${goto 190}%s${goto 280}${color3}"
		printf "${color2}${goto 10}Power${goto 85}${%s}%s c/kWh" right "%s\n", colour, cents(current), "Average", cents(average)
		printf label "%s %s" right "%s %s", "Low", cents(low), clock(low_at), "High", cents(high), clock(high_at)
		print_best("Today", today, tomorrow)
		print_best("Tonight", tonight, tonight_end)
	}
' "$cache"
