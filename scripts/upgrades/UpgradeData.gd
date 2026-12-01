@tool
class_name UpgradeData
extends Resource

## Data-driven upgrade definition stored as .tres resources in res://resources/upgrades/.

@export var id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export_enum("stat", "skill", "heal") var category: String = "stat"
@export_enum("Common", "Uncommon", "Rare", "Epic") var rarity: String = "Common"
@export var icon_id: String = "sword"
@export var max_stacks: int = 3
@export var accent_color: Color = Color("#38bdf8")

@export_group("Scannable Stat Lines")
@export var benefits: PackedStringArray = PackedStringArray()
@export var drawbacks: PackedStringArray = PackedStringArray()

@export_group("Stat Modifiers")
@export var damage_mult_add: float = 0.0
@export var backstab_mult_add: float = 0.0
@export var move_speed_add: float = 0.0
@export var max_health_add: float = 0.0
@export var haste_add: float = 0.0
@export var attack_speed_mult_add: float = 0.0
@export var mark_pop_mult_add: float = 0.0
@export var hunter_extra_charges: int = 0
@export var heal_amount: float = 0.0

@export_group("Skill Augments")
@export var augments: PackedStringArray = PackedStringArray()
