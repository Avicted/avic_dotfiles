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

gawk -v now="$(date +%s)" -v today="$(date -d 'today 00:00' +%s)" -v tomorrow="$(date -d 'tomorrow 00:00' +%s)" '
	function clock(moment) { return strftime("%H:%M", moment) }
	function cents(price) { return sprintf("%.1f", price / 1000) }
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
		for (i = 1; i + 7 <= ahead; i++) {
			if (start[i + 7] - start[i] != 7 * 900) continue
			total = 0
			for (j = i; j < i + 8; j++) total += price[j]
			if (!has_best || total < best) { best = total; best_at = start[i]; has_best = 1 }
		}
		colour = current >= 20000 ? "color5" : current > average ? "color4" : "color3"
		label = "${color2}${goto 10}%s${goto 85}${color3}"
		right = "${color2}${goto 190}%s${goto 280}${color3}"
		printf "${color2}${goto 10}Power${goto 85}${%s}%s c/kWh" right "%s\n", colour, cents(current), "Average", cents(average)
		printf label "%s %s" right "%s %s", "Low", cents(low), clock(low_at), "High", cents(high), clock(high_at)
		if (has_best) printf "\n" label "%s" right "%s", "Best 2h", clock(best_at), "Costs", cents(best / 8)
	}
' "$cache"
