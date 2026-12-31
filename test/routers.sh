#!/bin/sh
# Do two games find each other through real routers? Every scene below is a separate small internet, made of network namespaces: a server that tells a game the
# game's address (STUN) and a meeting point, two routers made by Linux, and a player behind each. test/routers.gd plays the servers and the players.
#   SUITES=routers scripts/test.sh, or test/routers.sh: all scenes at once, 30 seconds. SCENES="strict-host both-strict" test/routers.sh for some
if [ "$(id -u)" != 0 ]; then # only root may make networks: in a container, or on GitHub with sudo
	cd "$(dirname "$0")/.." || exit 1
	[ "$GODOT" ] && exec sudo GODOT="$GODOT" SCENES="$SCENES" test/routers.sh
	docker image inspect godot-routers > /dev/null 2>&1 || docker build -q -t godot-routers - <<'D' || exit 1
FROM godot-arm
RUN apt-get update && apt-get install -y --no-install-recommends iproute2 iptables && rm -rf /var/lib/apt/lists/*
D
	exec docker run --rm --init --privileged -e SCENES -v "$PWD":/game:ro --entrypoint sh godot-routers -c 'mkdir /tmp/g && cp -r game test project.godot /tmp/g && cd /tmp/g && test/routers.sh'
fi
godot=${GODOT:-godot}
all="friendly touchy-host touchy-guest both-touchy slow-host hidden-host hidden-guest strict-host strict-guest both-strict relay relay-touchy relay-dead relay-wrong relay-stops relay-wifi six one-home one-home-firewall open-port no-meeting upnp dead-meeting wifi new-address sleep slow"
world=203.0.113.1

net() { ip netns exec "$@"; }

# router <scene> <a or b> <address outside> <address inside> <friendly, strict, hidden or touchy>
router() {
	r=$1-$2
	ip netns add "$r"
	ip link add wan netns "$r" type veth peer name "$2" netns "$1-world"
	net "$1-world" sh -c "ip link set dev $2 master hub up"
	ip link add lan netns "$r" type bridge
	net "$r" sh -c "ip link set lo up; ip link set wan up; ip link set lan up; ip addr add $3/24 dev wan; ip addr add $4/24 dev lan
		echo 1 > /proc/sys/net/ipv4/ip_forward
		iptables -P INPUT DROP; iptables -P FORWARD DROP; iptables -A INPUT -i lan -j ACCEPT
		iptables -A FORWARD -i lan -j ACCEPT; iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT"
	# A friendly router keeps the port of the game for everybody. A strict router makes up another port for every address and port the game writes to
	# A hidden router is strict, but looks friendly to the server that tells a game the game's address. A touchy router remembers a stranger's packet, and gives the
	# game another port when the game writes to that stranger: the Macs of GitHub are behind such a router now and then
	case $5 in strict | hidden) more=--random-fully ;; *) more= ;; esac
	[ "$5" != hidden ] || net "$r" iptables -t nat -A POSTROUTING -o wan -d $world -j MASQUERADE
	net "$r" iptables -t nat -A POSTROUTING -o wan -j MASQUERADE $more
	[ "$5" != touchy ] || net "$r" iptables -P INPUT ACCEPT
}

# player <scene> <host or guest> <a or b, the router> <address> <address of the router>
player() {
	p=$1-$2
	ip netns add "$p"
	ip link add eth0 netns "$p" type veth peer name "$2" netns "$1-$3"
	net "$1-$3" ip link set dev "$2" master lan up
	net "$p" sh -c "ip link set lo up; ip link set eth0 up; ip addr add $4/24 dev eth0; ip route add default via $5"
}

scene() {
	s=$1 dir=$(mktemp -d) a=friendly b=friendly where=b at=10.2.0 meet=ws://$world:8080 stun=$world outside=- want=in then= fps=60 relay=off
	case $s in
		touchy-host) a=touchy ;;
		touchy-guest) b=touchy ;;
		both-touchy) a=touchy b=touchy want=blocked ;; # each knock spoils the other game's way
		slow-host) b=touchy fps=4 ;; # a computer that draws four pictures a second still guesses fast enough
		hidden-host) a=hidden ;;
		hidden-guest) b=hidden ;;
		strict-host) a=strict ;;
		strict-guest) b=strict ;;
		both-strict) a=strict b=strict want=blocked ;; # and the meeting point has no relay
		relay) a=strict b=strict relay=on ;; # the very last way (relay.gd), over the pretended relay in test/turn.gd
		relay-touchy) a=touchy b=touchy relay=on ;;
		relay-dead) a=strict b=strict relay=dead want=blocked ;; # nobody has the address of the relay
		relay-wrong) a=strict b=strict relay=wrong want=blocked ;; # the relay doesn't know the sign-in
		relay-stops) a=strict b=strict relay=on then=stops ;; # in the middle of a fight, and begins anew without any address
		relay-wifi) a=strict b=strict relay=on then=wifi ;;
		six) a=strict b=strict stun=$world,2001:db8::1 ;;
		one-home*) where=a at=10.1.0 ;;
		open-port) a=strict b=strict outside=203.0.113.10 ;;
		no-meeting) meet=off want=far ;;
		upnp) a=strict b=strict outside=upnp ;;
		dead-meeting) a=strict b=strict outside=203.0.113.10 meet=ws://203.0.113.99:8080 stun=203.0.113.99 ;; # nobody has that address
		wifi) then=wifi ;;
		new-address) then=moves ;;
		sleep) then=sleeps ;;
		slow) then=floors ;;
	esac
	ip netns add "$s-world"
	ip link add hub netns "$s-world" type bridge
	net "$s-world" sh -c "ip link set lo up; ip link set hub up; ip addr add $world/24 dev hub"
	router "$s" a 203.0.113.10 10.1.0.1 $a
	router "$s" b 203.0.113.20 10.2.0.1 $b
	player "$s" host a 10.1.0.2 10.1.0.1
	player "$s" guest $where $at.3 $at.1
	case $s in
		open-port | dead-meeting) # opened by hand, or by the router when asked
			net "$s-a" iptables -t nat -A PREROUTING -i wan -p udp --dport 27414 -j DNAT --to 10.1.0.2
			net "$s-a" iptables -A FORWARD -i wan -p udp -d 10.1.0.2 --dport 27414 -j ACCEPT ;;
		one-home-firewall) # as Windows does until the player says yes
			net "$s-host" sh -c "iptables -P INPUT DROP; iptables -A INPUT -i lo -j ACCEPT; iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT" ;;
		six) six "$s" ;;
		slow) for r in a b; do net "$s-$r" tc qdisc add dev wan root netem delay 150ms loss 3%; done ;;
		wifi | relay-wifi | new-address | sleep) changes "$s" "$dir" & ;;
	esac
	[ $s = upnp ] && net "$s-a" ip addr add 5.5.5.10/32 dev wan && net "$s-b" ip route add 5.5.5.10/32 via 203.0.113.10 && net "$s-a" timeout 60 "$godot" --headless --max-fps 60 --script test/routers.gd -- router "$dir" $outside $want > "$dir/router.txt" 2>&1 &
	for who in world host guest; do
		[ $who = host ] && f=$fps || f=60
		net "$s-$who" timeout 60 "$godot" --headless --max-fps $f --script test/routers.gd -- $who "$dir" $outside $want "--meet=$meet" "--stun=$stun" "--then=$then" "--relay-is=$relay" > "$dir/$who.txt" 2>&1 &
	done
	wait
	grep -hE "^(PASS|FAIL)" "$dir/host.txt" "$dir/guest.txt" | sed "s/^\(PASS\|FAIL\) /\1 $s: /"
	grep -hE "ERROR|WARNING" -A3 "$dir"/*.txt | grep -v "add port mapping" | sed "s/^/  $s: /" | head -20
	[ "$(grep -hc "^PASS.*all well" "$dir/host.txt" "$dir/guest.txt" | tr '\n' ' ')" = "1 1 " ] || { echo "FAIL $s: a player never got through"; tail -n 5 "$dir"/*.txt; }
	for n in world a b host guest; do ip netns del "$s-$n"; done
}

# What happens to a line while two players play. The guest says when (code.now), and hears when the change is over (code.after).
changes() {
	timeout 30 sh -c "until [ -e $2/code.now ]; do sleep 0.1; done" || return
	case $1 in
		wifi | relay-wifi) # the guest's Wi-Fi is gone for 2 seconds, and later for 20
			for long in 2 20; do
				net "$1-b" iptables -I FORWARD -j DROP
				sleep $long
				net "$1-b" iptables -D FORWARD -j DROP
				touch "$2/code.after$long"
				sleep 4
			done ;;
		new-address) # the host's home gets another address on the internet
			net "$1-a" sh -c "ip addr del 203.0.113.10/24 dev wan; ip addr add 203.0.113.11/24 dev wan"
			touch "$2/code.after" ;;
		sleep) # the host closes the laptop for a moment
			host=$(ip netns pids "$1-host")
			kill -STOP $host
			sleep 8
			kill -CONT $host
			touch "$2/code.after" ;;
	esac
}

# With IPv6 every computer has an address that the internet knows, and the routers only keep strangers out
six() {
	net "$1-world" ip addr add 2001:db8::1/64 dev hub nodad
	for r in "a 10 host" "b 20 guest"; do
		set -- "$1" $r
		net "$1-$2" sh -c "ip addr add 2001:db8::$3/64 dev wan nodad; ip addr add 2001:db8:$3::1/64 dev lan nodad; echo 1 > /proc/sys/net/ipv6/conf/all/forwarding
			ip6tables -P FORWARD DROP; ip6tables -A FORWARD -i lan -j ACCEPT; ip6tables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT"
		net "$1-$4" sh -c "ip addr add 2001:db8:$3::2/64 dev eth0 nodad; ip -6 route add default via 2001:db8:$3::1"
		net "$1-world" ip -6 route add "2001:db8:$3::/64" via "2001:db8::$3"
	done
	net "$1-a" ip -6 route add 2001:db8:20::/64 via 2001:db8::20
	net "$1-b" ip -6 route add 2001:db8:10::/64 via 2001:db8::10
}

ulimit -n 256 # as many open files as a Mac gives an app
out=$(mktemp)
for s in ${SCENES:-$all}; do # the engine asks for a router with doors only for some seconds, and beside all the others the answer now and then came too late
	[ "$s" = upnp ] || scene "$s" > "$out.$s" 2>&1 &
done
wait
for s in ${SCENES:-$all}; do [ "$s" != upnp ] || scene "$s" > "$out.$s" 2>&1; done
for s in ${SCENES:-$all}; do cat "$out.$s"; done | tee "$out"
grep -q "^FAIL" "$out" && { echo FAILED; exit 1; }
echo "ALL PASSED"
