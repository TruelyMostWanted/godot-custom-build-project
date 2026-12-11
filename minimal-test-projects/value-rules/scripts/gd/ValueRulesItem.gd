class_name ValueRulesItem
extends Resource
## Item of the Value Rules guide: a flag, an enum, a color and a resource with a file.

enum Category { CATEGORY_WEAPON, CATEGORY_ARMOR }

@export_flags("FIRE", "ICE", "POISON") var elements: int = 0
@export var category: Category = Category.CATEGORY_WEAPON
@export var tint: Color = Color(1, 0.5, 0, 0.5)
@export var icon: Texture2D
