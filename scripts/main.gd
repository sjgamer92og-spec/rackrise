extends Node
## Entry point: builds the 3D hall, the UI layer and the audio, then applies
## display settings (quality, safe area, keep-awake).

var world: DataCenter3D
var hud: HUD
var sfx: SoundFX
var canvas: CanvasLayer


func _ready() -> void:
	Engine.max_fps = 60
	DisplayServer.screen_set_keep_on(true)
	world = DataCenter3D.new()
	world.name = "DataCenter3D"
	add_child(world)
	world.setup(Game)

	canvas = CanvasLayer.new()
	canvas.name = "UI"
	canvas.layer = 10
	add_child(canvas)
	hud = HUD.new()
	hud.name = "HUD"
	hud.world = world
	canvas.add_child(hud)

	sfx = SoundFX.new()
	add_child(sfx)

	Bus.quality_changed.connect(_apply_quality)
	Bus.settings_changed.connect(_apply_quality.bind(-1))
	Bus.notify.connect(_on_notify)
	_apply_quality(int(Game.s.settings.quality))
	Game.save_now()


func _apply_quality(q: int) -> void:
	if q < 0:
		q = int(Game.s.settings.quality)
	var scale: float = [0.7, 0.85, 1.0][clampi(q, 0, 2)]
	var vp := get_viewport()
	vp.scaling_3d_scale = scale
	if q >= 2:
		vp.msaa_3d = Viewport.MSAA_2X
	else:
		vp.msaa_3d = Viewport.MSAA_DISABLED
	var show_leds := q >= 1
	world.set_meta("detailed", show_leds)
	world._on_quality(q)


func _on_notify(_text: String, kind: String) -> void:
	if sfx == null:
		return
	match kind:
		"good": sfx.play("cash")
		"bad": sfx.play("bad")
		"warn": sfx.play("warn")
		_: sfx.play("click")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			hud.back()
