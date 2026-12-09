class_name ShopItemChecked
extends Resource
## A user class whose setter limits the value: load_array() runs it. Same as scripts/cs/ShopItemCheckedCs.cs.

@export var level: int = 1:
	set(value):
		level = clampi(value, 1, 99)
