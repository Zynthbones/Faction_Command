class_name Net
extends RefCounted
## Online play over the internet or a home network (Godot's ENet).
## Static, like Session, so the connection survives the change from menu to game screen.
## Messages are Dictionaries sent with SceneMultiplayer.send_bytes and arrive on its
## peer_packet signal (no RPCs, so the two screens need no matching node paths).
##
## Join codes (for now): the host's IPv4 address packed into 7 characters. They work on the
## same computer and on a home network; across the internet the host needs port PORT
## forwarded. A small join-code server (netfox.noray) replaces this in a later phase.

const PORT := 47317
const PROTOCOL := 1       # bump when messages or rules change in a way old games cannot follow
const CODE_CHARS := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"   # no 0/O or 1/I look-alikes

static var online := false
static var is_host := false


static func host(tree: SceneTree) -> String:
	close(tree)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 1)
	if err != OK:
		return ""
	tree.get_multiplayer().multiplayer_peer = peer
	is_host = true
	return code_for(local_ipv4())


## Returns "" on success, or an error to show.
static func join(tree: SceneTree, code: String) -> String:
	close(tree)
	var ip := ip_for(code)
	if ip == "":
		return "That code is not valid. Codes are 7 letters and numbers."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		return "Could not start connecting."
	tree.get_multiplayer().multiplayer_peer = peer
	is_host = false
	return ""


static func send(tree: SceneTree, msg: Dictionary) -> void:
	var mp := tree.get_multiplayer() as SceneMultiplayer
	if mp.multiplayer_peer == null or mp.multiplayer_peer is OfflineMultiplayerPeer:
		return
	mp.send_bytes(var_to_bytes(msg), 0, MultiplayerPeer.TRANSFER_MODE_RELIABLE)


## Decodes a packet; returns {} for anything that is not a plain message Dictionary.
static func decode(bytes: PackedByteArray) -> Dictionary:
	var v = bytes_to_var(bytes)   # never bytes_to_var_with_objects: no code from the other side
	return v if v is Dictionary else {}


static func close(tree: SceneTree) -> void:
	var mp := tree.get_multiplayer()
	if mp.multiplayer_peer != null and not mp.multiplayer_peer is OfflineMultiplayerPeer:
		mp.multiplayer_peer.close()
	mp.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false


## A private-network address if there is one (what another computer at home can reach).
static func local_ipv4() -> String:
	var best := "127.0.0.1"
	for a in IP.get_local_addresses():
		if a.count(".") != 3 or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("192.168.") or a.begins_with("10."):
			return a
		best = a
	return best


static func code_for(ip: String) -> String:
	var parts := ip.split(".")
	var n := 0
	for p in parts:
		n = n * 256 + int(p)
	var out := ""
	for i in 7:
		out = CODE_CHARS[n % 32] + out
		n /= 32
	return out


static func ip_for(code: String) -> String:
	code = code.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if code.length() != 7:
		return ""
	var n := 0
	for ch in code:
		var i := CODE_CHARS.find(ch)
		if i < 0:
			return ""
		n = n * 32 + i
	if n >= 1 << 32:
		return ""
	return "%d.%d.%d.%d" % [(n >> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255]
