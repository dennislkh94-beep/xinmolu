class_name BattlePhase
extends RefCounted
## 戰鬥流程狀態（參考老李 BattleStateManager 精簡集）。

enum Phase {
	IDLE,
	ROUND_START,
	TURN_START,
	PLAYER_TURN,
	ENEMY_TURN,
	TURN_END,
	ROUND_END,
	VICTORY,
	DEFEAT,
	DRAW,
}

signal phase_changed(previous: Phase, next: Phase)

var current: Phase = Phase.IDLE
var previous: Phase = Phase.IDLE


func is_in(p: Phase) -> bool:
	return current == p


func is_terminal() -> bool:
	return current in [Phase.VICTORY, Phase.DEFEAT, Phase.DRAW]


func change(next: Phase) -> void:
	if current == next:
		return
	previous = current
	current = next
	phase_changed.emit(previous, current)


static func label(p: Phase) -> String:
	match p:
		Phase.IDLE:
			return "IDLE"
		Phase.ROUND_START:
			return "ROUND_START"
		Phase.TURN_START:
			return "TURN_START"
		Phase.PLAYER_TURN:
			return "PLAYER_TURN"
		Phase.ENEMY_TURN:
			return "ENEMY_TURN"
		Phase.TURN_END:
			return "TURN_END"
		Phase.ROUND_END:
			return "ROUND_END"
		Phase.VICTORY:
			return "VICTORY"
		Phase.DEFEAT:
			return "DEFEAT"
		Phase.DRAW:
			return "DRAW"
		_:
			return "?"
