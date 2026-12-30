class_name Ser
## Saves and restores every script variable of a plain object, so nothing can be forgotten.

static func dump(o: Object, skip: Array = []) -> Dictionary:
	var d := {}
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type != TYPE_OBJECT and p.type != TYPE_CALLABLE and not p.name in skip:
			var v: Variant = o.get(p.name)
			d[p.name] = v.duplicate(true) if v is Array or v is Dictionary else v
	return d

static func restore(o: Object, d: Dictionary) -> void:
	for k: String in d:
		var v: Variant = d[k]
		if v is Array:
			var a: Array = o.get(k)
			a.assign(v.duplicate(true))
		else:
			o.set(k, v.duplicate(true) if v is Dictionary else v)
