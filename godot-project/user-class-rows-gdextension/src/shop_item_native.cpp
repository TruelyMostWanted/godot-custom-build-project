#include "shop_item_native.h"

#include <godot_cpp/core/class_db.hpp>

// BIND_FIELD(Variant::INT, id) binds get_id(), set_id() and the property "id".
#define BIND_FIELD(m_type, m_name, ...)                                                     \
	ClassDB::bind_method(D_METHOD("get_" #m_name), &ShopItemNative::get_##m_name);          \
	ClassDB::bind_method(D_METHOD("set_" #m_name, "value"), &ShopItemNative::set_##m_name); \
	ADD_PROPERTY(PropertyInfo(m_type, #m_name __VA_OPT__(, ) __VA_ARGS__), "set_" #m_name, "get_" #m_name);

void ShopItemNative::_bind_methods() {
	BIND_FIELD(Variant::INT, id)
	BIND_FIELD(Variant::STRING, item_name)
	BIND_FIELD(Variant::STRING, description)
	BIND_FIELD(Variant::INT, item_level)
	BIND_FIELD(Variant::INT, buy_price)
	BIND_FIELD(Variant::INT, sell_price)
	BIND_FIELD(Variant::INT, required_level)
	BIND_FIELD(Variant::INT, item_type, PROPERTY_HINT_ENUM, "WEAPON,ARMOR,POTION")
	BIND_FIELD(Variant::INT, rarity, PROPERTY_HINT_ENUM, "COMMON,UNCOMMON,RARE,EPIC")
	BIND_FIELD(Variant::INT, max_stack_size)
	BIND_FIELD(Variant::BOOL, tradable)
	BIND_FIELD(Variant::FLOAT, weight)
	BIND_ENUM_CONSTANT(WEAPON);
	BIND_ENUM_CONSTANT(ARMOR);
	BIND_ENUM_CONSTANT(POTION);
	BIND_ENUM_CONSTANT(COMMON);
	BIND_ENUM_CONSTANT(UNCOMMON);
	BIND_ENUM_CONSTANT(RARE);
	BIND_ENUM_CONSTANT(EPIC);
}
