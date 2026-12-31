extends "res://scripts/data/UpgradeData.gd"

@export var base_strike_count: int = 12
@export var base_damage: float = 32.0
@export var base_range: float = 220.0
@export var base_cooldown: float = 11.0

func strike_count_at(level: int) -> int:
	return base_strike_count + 3 * level

func damage_at(level: int) -> float:
	return base_damage * pow(1.20, level)

func range_at(level: int) -> float:
	return base_range * pow(1.10, level)

func cooldown_at(level: int) -> float:
	return maxf(8.0, base_cooldown - 0.5 * level)
