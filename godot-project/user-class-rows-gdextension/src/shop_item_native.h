#pragma once

#include <godot_cpp/classes/resource.hpp>

using namespace godot;

// A member with its getter and setter, for the property binding in shop_item_native.cpp.
#define FIELD(m_type, m_name, m_default)                      \
	m_type m_name = m_default;                                \
	m_type get_##m_name() const { return m_name; }            \
	void set_##m_name(m_type p_value) { m_name = p_value; }

// The #471 Item fields as a native class: the same properties as shop_item.gd, written in C++.
class ShopItemNative : public Resource {
	GDCLASS(ShopItemNative, Resource)

public:
	enum ItemType { WEAPON, ARMOR, POTION };
	enum Rarity { COMMON, UNCOMMON, RARE, EPIC };

	FIELD(int64_t, id, 0)
	FIELD(String, item_name, String())
	FIELD(String, description, String())
	FIELD(int64_t, buy_price, 0)
	FIELD(int64_t, sell_price, 0)
	FIELD(int64_t, required_level, 0)
	FIELD(int64_t, item_type, WEAPON)
	FIELD(int64_t, rarity, COMMON)
	FIELD(int64_t, max_stack_size, 1)
	FIELD(bool, tradable, false)
	FIELD(double, weight, 0.5)

	// A setter that limits the value: load_array() runs it like any other setter.
	int64_t item_level = 1;
	int64_t get_item_level() const { return item_level; }
	void set_item_level(int64_t p_level) { item_level = p_level < 1 ? 1 : (p_level > 99 ? 99 : p_level); }

protected:
	static void _bind_methods();
};

VARIANT_ENUM_CAST(ShopItemNative::ItemType);
VARIANT_ENUM_CAST(ShopItemNative::Rarity);
