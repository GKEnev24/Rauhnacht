class_name Interactable
extends Node3D
## Something the player can use. The player picks the nearest enabled one in reach.

var prompt := ""
var reach := 1.9
var enabled := true
var action: Callable


static func make(parent: Node3D, text: String, radius: float, on_use: Callable, offset := Vector3.ZERO) -> Interactable:
	var i := Interactable.new()
	i.prompt = text
	i.reach = radius
	i.action = on_use
	i.position = offset
	i.add_to_group("interactable")
	parent.add_child(i)
	return i
