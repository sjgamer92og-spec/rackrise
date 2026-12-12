extends Node

func _ready() -> void:
	await get_tree().process_frame
	Bus.notify.connect(func(t, k): print("  NOTIFY[%s] %s" % [k, t]))
	Game.reset_save()
	print("start %.2f" % float(Game.s.money))
	Game.purchase("hw", "rack")
	print("after buy %.2f" % float(Game.s.money))
	for i in range(12):
		Game.tick(1.0)
		print("t=%d money=%.2f net=%.2f build=%d" % [i + 1, float(Game.s.money), float(Game.stats.net_h), Game.s.build.size()])
	get_tree().quit(0)
