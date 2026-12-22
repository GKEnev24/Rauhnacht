class_name Figure
extends Node3D
## A rigged character: clip playback with crossfades, blinking, talking and turning to face people.

const ONCE := ["lift", "hold"]

var who := ""
var anim: AnimationPlayer
var skeleton: Skeleton3D
var talking := false
var face_target: Node3D
var home_yaw := 0.0
var _eyes := -1
var _mouth := -1
var _blink := randf() * 3.0
var _mouth_open := 0.0
var _clip := ""


static func make(model: String, parent: Node3D) -> Figure:
	var f := Figure.new()
	f.who = model
	parent.add_child(f)
	var m := Assets.spawn("characters/" + model)
	f.add_child(m)
	f.anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	f.skeleton = m.find_children("*", "Skeleton3D", true, false)[0]
	f._eyes = f.skeleton.find_bone("eyes")
	f._mouth = f.skeleton.find_bone("mouth")
	for clip in f.anim.get_animation_list():
		var a := f.anim.get_animation(clip)
		a.loop_mode = Animation.LOOP_NONE if clip in ONCE else Animation.LOOP_LINEAR
		# Eyes and mouth belong to code, not to the clips.
		for i in range(a.get_track_count() - 1, -1, -1):
			if String(a.track_get_path(i).get_concatenated_subnames()) in ["eyes", "mouth"]:
				a.remove_track(i)
	f.play("idle", 0.0)
	f.anim.seek(randf() * 3.0, true)
	Assets.set_param(f, "lit", 1.0)
	return f


func play(clip: String, blend := 0.35, speed := 1.0) -> void:
	if clip == _clip:
		anim.speed_scale = speed
		return
	_clip = clip
	anim.speed_scale = speed
	anim.play(clip, blend)


func talk(on: bool) -> void:
	talking = on
	if _clip in ["idle", "talk"]:
		play("talk" if on else "idle", 0.5)


func _process(delta: float) -> void:
	_blink -= delta
	if _eyes >= 0:
		var shut := 0.0
		if _blink < 0.0:
			_blink = randf_range(2.0, 5.5)
		elif _blink < 0.14:
			shut = sin(_blink / 0.14 * PI)
		skeleton.set_bone_pose_scale(_eyes, Vector3(1, 1.0 - 0.92 * shut, 1))
	if _mouth >= 0:
		var t := Time.get_ticks_msec() * 0.001
		var want := absf(sin(t * 13.0) * sin(t * 7.7)) if talking else 0.0
		_mouth_open = lerpf(_mouth_open, want, 1.0 - exp(-22.0 * delta))
		skeleton.set_bone_pose_scale(_mouth, Vector3(1.0 - 0.25 * _mouth_open, 1.0 + 2.0 * _mouth_open, 1))
	if face_target != null and _clip != "sit":
		var d := face_target.global_position - global_position
		var near := Vector2(d.x, d.z).length() < 5.0
		var yaw := atan2(d.x, d.z) if near else home_yaw
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-4.0 * delta))
