class_name TurnOrder
extends RefCounted
## 速度序行動佇列（參考老李 TurnOrderManager：高速度先動，pop 取下一位）。

## 本大回合完整順序（供 UI 顯示）。
var round_order: Array[Combatant] = []
## 尚未行動的佇列（含即將 pop 者）。
var queue: Array[Combatant] = []
var current: Combatant = null


func clear() -> void:
	round_order.clear()
	queue.clear()
	current = null


func build_queue(living_units: Array[Combatant]) -> void:
	clear()
	var sorted: Array[Combatant] = living_units.duplicate()
	sorted.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		if a.effective_speed() == b.effective_speed():
			return a.id < b.id
		return a.effective_speed() > b.effective_speed()
	)
	round_order = sorted
	queue = sorted.duplicate()


func has_next() -> bool:
	for c in queue:
		if c != null and c.is_alive():
			return true
	return false


## 取出下一位存活行動者；佇列空則回傳 null。
func pop_next() -> Combatant:
	while not queue.is_empty():
		var c: Combatant = queue.pop_front()
		if c != null and c.is_alive():
			current = c
			return c
	current = null
	return null


func remaining_including_current() -> Array[Combatant]:
	var out: Array[Combatant] = []
	if current != null and current.is_alive():
		out.append(current)
	for c in queue:
		if c != null and c.is_alive():
			out.append(c)
	return out


func order_label(include_speed: bool = true) -> String:
	var names: PackedStringArray = PackedStringArray()
	for c in round_order:
		if c == null or not c.is_alive():
			continue
		if include_speed:
			names.append("%s(速%d)" % [c.display_name, c.effective_speed()])
		else:
			names.append(c.display_name)
	return " → ".join(names)


func remaining_label() -> String:
	var units: Array[Combatant] = remaining_including_current()
	var names: PackedStringArray = PackedStringArray()
	for c in units:
		names.append(c.display_name)
	if names.is_empty():
		return "（無）"
	return " → ".join(names)
