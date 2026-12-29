extends RefCounted
# How friends get to this computer when the player hosts: the address the computer has at home, the address the home has on the internet, and the door in the
# router between the two. The router opens the door alone when asked (UPnP), and `shut` closes the door again. Asking takes some seconds, so a thread asks:
# look at `is_busy`. Where the router says no, only friends in the same home get in, and `why` says why.

const PORT := 27414 # and the next few, when two games run on one computer
const TRIES := 6 # ports
const PATIENCE := 1000 # milliseconds for the router to answer. Without a router the engine asks four times

static var thread: Thread
static var router: UPNP
static var outside := "" # the home's address on the internet, once friends from elsewhere get in
static var port := 0 # of the door in the router
static var why := "" # or why nobody gets in from outside: "none" (no router that knows how), "off" (the router says no), "shared" (the provider gives several homes one address together)

# The address other computers at home know this computer by, or "". Of several addresses the likeliest: real network cards before the made-up cards of virtual machines.
static func at_home() -> String:
	var best := ""
	var most := -1
	for card: Dictionary in IP.get_local_interfaces():
		var name := ("%s %s" % [card.name, card.friendly]).to_lower()
		var real := ["en", "eth", "wl", "wi-fi", "ethernet"].any(func(s: String) -> bool: return name.begins_with(s) or " " + s in name)
		var fake := ["docker", "bridge", "br-", "veth", "vmnet", "vethernet", "virtual", "utun", "tun", "tap", "tailscale", "wsl"].any(func(s: String) -> bool: return s in name)
		for address: String in card.addresses:
			if ":" in address or address.begins_with("127.") or address.begins_with("169.254."):
				continue
			fake = fake or address.begins_with("192.168.56.") # VirtualBox
			var good := (4 if real else 2) * int(not fake) + int(address.begins_with("192.168.")) + 1 if is_private(address) else 0
			if good > most:
				most = good
				best = address
	return best

# Whether that address only means something at home, or behind the provider's own router (100.64 to 100.127). Only for addresses with four numbers.
static func is_private(address: String) -> bool:
	var n := address.split(".")
	if n.size() != 4 or not address.is_valid_ip_address():
		return false
	var a := int(n[0])
	var b := int(n[1])
	return a in [0, 10, 127] or a == 172 and b in range(16, 32) or a == 192 and b == 168 or a == 169 and b == 254 or a == 100 and b in range(64, 128)

# Asks the router for a door to this port.
static func open(inside: int) -> void:
	finish()
	outside = ""
	why = ""
	router = null
	var here := at_home()
	if here and not is_private(here): # no router in between
		outside = here
		port = inside
		return
	router = UPNP.new() # not on the thread: the engine wants the first of a kind made here
	UPNPDevice.new()
	thread = Thread.new()
	thread.start(ask.bind(inside))

static func is_busy() -> bool:
	return thread != null and thread.is_alive()

static func finish() -> void:
	if thread:
		thread.wait_to_finish()
	thread = null

# On the thread.
static func ask(inside: int) -> void:
	router.discover(PATIENCE)
	if not router.get_device_count() or not router.get_gateway() or not router.get_gateway().is_valid_gateway():
		why = "shared" if range(router.get_device_count()).any(func(i: int) -> bool: return router.get_device(i).igd_status == UPNPDevice.IGD_STATUS_DISCONNECTED) else "none" # so the engine calls a router with an address that several homes share
		router = null
		return
	var said := UPNP.UPNP_RESULT_UNKNOWN_ERROR
	for k in TRIES: # another computer at home may have that door already
		port = inside + k
		said = router.add_port_mapping(port, inside, "Gravescraper", "UDP", 0) as UPNP.UPNPResult
		if said not in [UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING, UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MECHANISM]:
			break
	if said != UPNP.UPNP_RESULT_SUCCESS:
		router = null
		why = "off"
		return
	var address := router.query_external_address()
	if address == "" or is_private(address):
		why = "shared"
	else:
		outside = address

# Closes the door again, on a thread too. True once the door is shut, so call again until then: the router may still be busy with opening the door.
static func shut() -> bool:
	outside = ""
	if is_busy():
		return false
	finish()
	if not router:
		return true
	thread = Thread.new()
	thread.start(func() -> void:
		router.delete_port_mapping(port, "UDP")
		router = null)
	return false
