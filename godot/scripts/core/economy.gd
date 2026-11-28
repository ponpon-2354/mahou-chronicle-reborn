extends RefCounted
# Buying and selling against CoreGameState. Items without a purchase price are neither
# stocked nor sellable (that covers event items such as the return feather).

const MAX_STACK := 99

static func price_of(record: Dictionary) -> int:
	return int(record.get("price", 0))

# 40% of the purchase price, fractions of 1G dropped. Integer math: no float rounding.
static func sell_price(record: Dictionary) -> int:
	return price_of(record) * 40 / 100

static func stock(items: Array) -> Array:
	return items.filter(func(r): return str(r.get("kind", "")) == "consumable" and price_of(r) > 0)

static func buy(state: CoreGameState, record: Dictionary, count: int) -> bool:
	var id := str(record.get("id", ""))
	var owned := int(state.inventory.get(id, 0))
	var total := price_of(record) * count
	if count < 1 or price_of(record) <= 0 or total > state.gold or owned + count > MAX_STACK: return false
	state.gold -= total
	state.inventory[id] = owned + count
	return true

static func sell(state: CoreGameState, record: Dictionary, count: int) -> bool:
	var id := str(record.get("id", ""))
	var owned := int(state.inventory.get(id, 0))
	if count < 1 or count > owned or sell_price(record) <= 0: return false
	state.inventory[id] = owned - count
	state.gold += sell_price(record) * count
	return true
