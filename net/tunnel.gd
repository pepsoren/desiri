extends RefCounted
## Carries the game's packets through a WebSocket, for networks where UDP does not get through.
## The game talks to a port on this machine; a thread passes everything on, so that no frame holds it up.

var port := 0

var _udp := PacketPeerUDP.new()
var _thread := Thread.new()
var _over := false


func start(url: String) -> bool:
	if _udp.bind(0, "127.0.0.1") != OK:
		return false
	port = _udp.get_local_port()
	return _thread.start(_run.bind(url)) == OK


func stop() -> void:
	_over = true
	if _thread.is_started():
		_thread.wait_to_finish()
	_udp.close()


static func ticket_words(ticket: PackedByteArray) -> PackedByteArray:
	var b := "DESIRI+".to_ascii_buffer()
	b.append(1)
	b.append_array(ticket)
	return b


func _run(url: String) -> void:
	var web := WebSocketPeer.new()
	web.inbound_buffer_size = 1 << 18
	web.outbound_buffer_size = 1 << 17
	web.max_queued_packets = 1024
	var asked := false
	var ready := false
	var waiting: Array[PackedByteArray] = []
	if web.connect_to_url(url) != OK:
		return
	while not _over:
		web.poll()
		var how := web.get_ready_state()
		if how == WebSocketPeer.STATE_CLOSED:
			return
		if how == WebSocketPeer.STATE_OPEN and not asked:
			asked = true
			web.set_no_delay(true)
			var question := "DESIRI?".to_ascii_buffer()
			question.append(1)
			question.resize(256)
			web.send(question)
		while web.get_available_packet_count() > 0:
			var b := web.get_packet()
			if ready:
				_udp.put_packet(b)
			elif b.size() >= 45 and b.slice(0, 7).get_string_from_ascii() == "DESIRI!":
				web.send(ticket_words(b.slice(16, 32)))
				ready = true
				for held in waiting:
					web.send(held)
				waiting.clear()
		while _udp.get_available_packet_count() > 0:
			var b := _udp.get_packet()
			_udp.set_dest_address("127.0.0.1", _udp.get_packet_port())
			if ready:
				if web.get_current_outbound_buffered_amount() < 16384: # behind: the newest is all that matters
					web.send(b)
			elif waiting.size() < 32:
				waiting.append(b)
		OS.delay_usec(700)
	web.close()
	web.poll()
