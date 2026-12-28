#!/bin/sh
# Downloads the real recordings our generated sounds are matched to (test/match_sounds.mjs) into reference/.
# CC0 from OpenGameArt and Freesound. The recordings are only for comparing: never commit or ship the recordings.
cd "$(dirname "$0")/.." || exit 1
mkdir -p reference && touch reference/.gdignore
get() {
	page=$(curl -fsL "https://opengameart.org/content/$1") || { echo "MISSING $1"; return; }
	echo "$page" | grep -q "license-name.>CC0<" || { echo "NOT CC0 $1"; return; }
	mkdir -p "reference/$1"
	echo "$page" | grep -oE 'https://opengameart.org/sites/default/files/[^"]+\.(zip|7z|wav|ogg|flac|mp3)"' | tr -d '"' | grep -v audio_preview | sort -u | while read -r url; do
		file="reference/$1/$(basename "$url")"
		[ -f "$file" ] || curl -fsL --max-filesize 400000000 -o "$file" "$url" || echo "FAILED $url"
		case "$file" in *.zip | *.7z) [ -d "$file.d" ] || { mkdir "$file.d" && tar -xf "$file" -C "$file.d"; } ;; esac
	done
	echo "$1: $(find "reference/$1" -type f \( -iname '*.wav' -o -iname '*.ogg' -o -iname '*.flac' -o -iname '*.mp3' \) | wc -l) sounds"
}
# Public high-quality previews. Check the license on each sound page.
mkdir -p reference/freesound
for source in kevinkace/66778 kevinkace/66780 alegemaate/667284 leonelmail/504626 NeoSpica/504617 prozaciswack/82723 HenKonen/682137 \
	Archeos/325548 marc3122/556976 florianreichelt/563764 craigsmith/483313 Nox_Sound/559079 Vrymaa/802691 iwanPlays/512781 \
	SyntaxSeed/244229 unfa/211096 qubodup/442671 SyntaxSeed/244230 klakmart/108265 Magnesus/438989 RaspberryTickle/232145 el_boss/740198 sturmankin/272301 myfreesoundaccount1998/543243 mnslugger20/244138 Kobrakon47/569309 klangfabrik/232750 MrGungus/773863 MrGungus/773864 MrGungus/773865 MrGungus/773867 MrGungus/773868 \
	NinjaSharkStudios/712890 ecfike/177216 ecfike/177213 \
	MrGungus/773857 MrGungus/773859 MrGungus/773872 egomassive/536805 hinchinbrook/496836 \
	Mediasaur/788073 AKkingStudio/684167 craigsmith/675677; do
	id=${source##*/}
	file="reference/freesound/$id.mp3"
	[ -s "$file" ] && continue
	page=$(curl -fsSL "https://freesound.org/people/${source%/*}/sounds/$id/") || exit 1
	echo "$page" | grep -q 'creativecommons.org/publicdomain/zero/' || { echo "NOT CC0 $source"; exit 1; }
	url=$(echo "$page" | grep -oE "https://cdn.freesound.org/previews/[0-9]+/${id}_[0-9]+-hq.mp3" | head -1)
	curl -fsSL "$url" -o "$file.tmp" && mv "$file.tmp" "$file" || exit 1
done
for name in gunshots \
	2-gun-reloads gun-reload-sounds handgun-reload-sound-effect shotgun-reload-sound-effects \
	8-wet-squish-slurp-impacts 2-wooden-squish-splatter-sequences fly-swatter-squish-sound squish-sounds-effects ripping-into-meat monster-ripping-into-fish \
	fleshy-bone-breaksnap-sfx deep-bone-crackbreak-sfx 75-cc0-breaking-falling-hit-sfx \
	zombie-moans zombie-pain zombies-sound-pack undead-moans zombie-noises-and-moans monster-snarls cc0-deep-monster-roar \
	different-steps-on-wood-stone-leaves-gravel-and-mud 100-cc0-sfx 100-cc0-sfx-2 \
	explosions-4 dynamite-sound-effect muffled-distant-explosion rain-long-thunder electricity-game-sound-pack \
	37-hitspunches punch 40-wet-towel-clubpoundhitattack-sounds 12-wet-towel-hittingfallingpunching-floor-sounds impact \
	80-cc0-creature-sfx 80-cc0-creture-sfx-2 16-monster-growls horror-scream1 evil-creature zombie-skeleton-monster-voice-effects hungry-ghoul monster-sound-pack-volume-1 silent-beast-growls4 monster-or-beast-sounds \
	heartbeat-single-sound 5-hit-sounds-dying metal-footsteps-on-concrete mild-wind-background-noise storm-arwen-2022 swishes-sound-pack glass-break; do
	get "$name" &
done
wait
