extends SceneTree
# Diagnostic only. Request a public documentation page, never a game invite.
func _initialize():call_deferred("begin")
func begin():
	Engine.max_fps=32
	for host in ["developers.cloudflare.com","trycloudflare.com","api.trycloudflare.com"]:
		var ip_id=IP.resolve_hostname_queue_item(host)
		var deadline=Time.get_ticks_msec()+5000
		while IP.get_resolve_item_status(ip_id)==IP.RESOLVER_STATUS_WAITING and Time.get_ticks_msec()<deadline:await process_frame
		print("DNS ",host," state ",IP.get_resolve_item_status(ip_id)," count ",IP.get_resolve_item_addresses(ip_id).size())
		IP.erase_resolve_item(ip_id)
	var client=HTTPClient.new()
	var result=client.connect_to_host("developers.cloudflare.com",443,TLSOptions.client())
	print("TLS start ",result)
	var prev=-1
	var deadline=Time.get_ticks_msec()+9700
	while Time.get_ticks_msec()<deadline:
		client.poll()
		var status=client.get_status()
		if prev!=status:
			print("HTTPS state ",status)
			prev=status
		if status==HTTPClient.STATUS_CONNECTED:
			if client.has_response():
				print("RESPONSE ",client.get_response_code())
				break
			client.request(HTTPClient.METHOD_HEAD,"/network/websockets/",["User-Agent: RotkammConnectionTest/4.0"])
		if status==HTTPClient.STATUS_BODY or client.has_response():
			print("RESPONSE ",client.get_response_code())
			break
		if status in [HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CONNECTION_ERROR,HTTPClient.STATUS_TLS_HANDSHAKE_ERROR,HTTPClient.STATUS_CANT_RESOLVE]:break
		await process_frame
	client.close()
	quit()
