class_name Item extends Resource

enum ItemKind { WEAPON, ARMOR, POTION }
enum RarityKind { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

@export var Id: int = 0
@export var Name: String = ""
@export var Description: String = ""
@export var ItemLevel: int = 0
@export var BuyPrice: int = 0
@export var SellPrice: int = 0
@export var RequiredLevel: int = 0
@export var ItemType: ItemKind = ItemKind.WEAPON
@export var Rarity: RarityKind = RarityKind.COMMON
@export var MaxStackSize: int = 0
