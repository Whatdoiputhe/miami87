class_name Lying
extends Node3D
## Things that have been put down, where they were put down.

var sim: CitySim
var _on := {}
var _t := 0.0

func _process(dt: float) -> void:
	_t -= dt
	if sim == null or _t > 0.0: return
	_t = .25; var here := sim.player.pos; var now := {}
	for o: Dictionary in sim.goods.loose:
		if o.pos.distance_to(here) > 45.0: continue
		now[o.id] = true; if _on.has(o.id): continue
		var m := MeshInstance3D.new(); m.mesh = ThingArt.mesh(o.k); m.layers = 3; add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, o.yaw), o.pos); _on[o.id] = m
	for id: int in _on.keys(): if not now.has(id): _on[id].queue_free(); _on.erase(id)
