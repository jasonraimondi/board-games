extends AcceptDialog
## Shows the saved pictures as a web page to the home network, only while this window is open.

const PORT := 8080
const PATIENCE_MSEC := 15000
const TYPES := {"png": "image/png", "gif": "image/gif", "jpg": "image/jpeg", "webp": "image/webp"}

var server := TCPServer.new()
var visitors: Array[Visitor] = []


class Visitor:
	var peer: StreamPeerTCP
	var request := PackedByteArray()
	var reply := PackedByteArray()
	var since := Time.get_ticks_msec()

	func _init(_peer: StreamPeerTCP) -> void:
		peer = _peer


func _init() -> void:
	title = "Copy to computer"
	ok_button_text = "Done"
	visibility_changed.connect(_on_visibility_changed)


func menu_item_clicked() -> void:
	var error := server.listen(PORT)
	if error != OK:
		dialog_text = "This does not work now: %s" % error_string(error)
	elif home_addresses().is_empty():
		dialog_text = "Board is not on a home network."
	else:
		dialog_text = (
			"On a computer on the same Wi-Fi, open this address in a web browser:\n\n%s\n\n"
			+ "It shows the saved pictures until you tap Done."
		)
		dialog_text %= "\n".join(home_addresses())
	popup_centered_clamped()
	Global.dialog_open(true)


func home_addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		var private_172 := address.begins_with("172.") and int(address.split(".")[1]) in range(16, 32)
		if address.begins_with("192.168.") or address.begins_with("10.") or private_172:
			found.append("http://%s:%s" % [address, PORT])
	return found


func _on_visibility_changed() -> void:
	set_process(visible)
	if visible:
		return
	server.stop()
	visitors.clear()
	Global.dialog_open(false)


func _process(_delta: float) -> void:
	while server.is_connection_available():
		visitors.append(Visitor.new(server.take_connection()))
	visitors = visitors.filter(_serve)


## Returns false when the visitor is done or gone.
func _serve(visitor: Visitor) -> bool:
	var peer := visitor.peer
	peer.poll()
	if (
		peer.get_status() != StreamPeerTCP.STATUS_CONNECTED
		or Time.get_ticks_msec() - visitor.since > PATIENCE_MSEC
	):
		return false
	if visitor.reply.is_empty():
		var waiting := peer.get_available_bytes()
		if waiting > 0:
			visitor.request.append_array(peer.get_data(waiting)[1])
		var text := visitor.request.get_string_from_ascii()
		if visitor.request.size() > 16384:
			return false
		if not text.contains("\r\n\r\n"):
			return true
		visitor.reply = answer(text.get_slice("\r\n", 0))
	var sent := peer.put_partial_data(visitor.reply)
	if sent[0] != OK:
		return false
	if sent[1] > 0:
		visitor.since = Time.get_ticks_msec()
		visitor.reply = visitor.reply.slice(sent[1])
	if visitor.reply.is_empty():
		peer.disconnect_from_host()
		return false
	return true


func answer(request_line: String) -> PackedByteArray:
	var folder := BoardTable.PICTURES
	var files := DirAccess.get_files_at(folder)
	var wanted := request_line.get_slice(" ", 1).trim_prefix("/").uri_decode()
	if not request_line.begins_with("GET "):
		return _reply("405 Method Not Allowed", "text/plain", PackedByteArray())
	if wanted.is_empty():
		return _reply("200 OK", "text/html; charset=utf-8", _page(files).to_utf8_buffer())
	# Only a name from the list, so that no path can lead out of the folder.
	if wanted not in files:
		return _reply("404 Not Found", "text/plain", "Not found".to_utf8_buffer())
	var type: String = TYPES.get(wanted.get_extension().to_lower(), "application/octet-stream")
	return _reply("200 OK", type, FileAccess.get_file_as_bytes(folder.path_join(wanted)))


func _page(files: PackedStringArray) -> String:
	var rows := ""
	for file in files:
		var link := file.uri_encode()
		var picture := ""
		if file.get_extension().to_lower() in TYPES:
			picture = '<img src="%s" alt="">' % link
		rows += '<li>%s<a href="%s" download>%s</a></li>' % [picture, link, file.xml_escape()]
	if rows.is_empty():
		rows = "<li>Nothing is saved yet.</li>"
	return (
		(
			'<!DOCTYPE html><html lang="en"><meta charset="utf-8"><title>Pixelorama</title>'
			+ "<style>body{font:18px system-ui;margin:2em}li{margin:1em 0}"
			+ "img{height:96px;margin-right:1em;vertical-align:middle;image-rendering:pixelated}"
			+ "</style><h1>Pictures on Board</h1><ul>%s</ul></html>"
		)
		% rows
	)


func _reply(status: String, type: String, body: PackedByteArray) -> PackedByteArray:
	var head := (
		(
			"HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %s\r\n"
			+ "X-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n"
		)
		% [status, type, body.size()]
	)
	return head.to_utf8_buffer() + body
