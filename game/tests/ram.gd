extends Node
## What each effect holds on the graphics card: switches one off for good after the other and prints the memory it gives back.
## godot --path game --resolution 1920x1080 res://tests/ram.tscn -- --sandbox --mission=1 --step=1

var main: Main


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(6.0).timeout
	var env: Environment = main.air.env
	var v := get_viewport()
	await _say("all")
	var steps := {
		"ssr": func() -> void: env.ssr_enabled = false,
		"ssil": func() -> void: env.ssil_enabled = false,
		"ssao": func() -> void: env.ssao_enabled = false,
		"volumetric": func() -> void: env.volumetric_fog_enabled = false,
		"glow": func() -> void: env.glow_enabled = false,
		"skin light": func() -> void: RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED),
		"lens": func() -> void: main.air._lens.visible = false,
		"msaa": func() -> void: v.msaa_3d = Viewport.MSAA_DISABLED,
		"smaa": func() -> void: v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED,
		"moon shadow": func() -> void: RenderingServer.directional_shadow_atlas_set_size(256, true),
		"lamp shadow": func() -> void: v.positional_shadow_atlas_size = 256,
		"decals": func() -> void:
			for d: Node in get_tree().root.find_children("*", "Decal", true, false):
				d.free(),
		"probes": func() -> void:
			for d: Node in get_tree().root.find_children("*", "ReflectionProbe", true, false):
				d.free(),
		"scale .5": func() -> void: v.scaling_3d_scale = 0.5,
		"player": func() -> void: main.player.visible = false; main.player.queue_free(),
		"story": func() -> void: main.story.free(),
		"wilds": func() -> void: main.wilds.free(),
		"valley": func() -> void: main.valley.free(),
		"air": func() -> void: main.air.free(),
	}
	for s: String in steps:
		steps[s].call()
		await _say("without " + s)
	Game.leave()


var _was := Vector3.ZERO


func _say(what: String) -> void:
	for i in 12:
		await get_tree().process_frame
	var now := Vector3(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)) / 1048576.0
	print("RAM %-20s video %5d (%+5d)  textures %5d (%+5d)  buffers %4d (%+4d)" % [what, now.x, now.x - _was.x, now.y, now.y - _was.y, now.z, now.z - _was.z])
	_was = now
