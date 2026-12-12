extends RefCounted
## All money is integer USD cents. The scene is only a view/controller.
const NAMES = ["Coffee", "Snacks", "Water", "Juice", "Fruit"]
const COST = [110, 75, 40, 100, 85]
const PRICE = [325, 225, 150, 300, 260]
const BASE = [2.0, 2.0, 2.0, 2.0, 2.0]
const FORMATS = ["Street stall", "Small shop", "Mini-market", "Supermarket", "Retail chain"]
const UPGRADE = [0, 4000, 8000, 14000, 24000]
const UNLOCK_DAY = [1, 3, 6, 10, 15]
const EXPENSE = [350, 550, 800, 1150, 1550]
const EVENTS = ["Neighborhood morning", "Sunny afternoon", "Office rush", "Market weekend"]
const EVENT_NOTES = ["A steady mix of everyday orders.", "More customers want water and juice.", "Coffee is particularly popular today.", "Snacks and fruit are in demand."]
const SAVE_PATH = "user://retail_cozy_2d_v1.json"
const BOX_SIZE = 6
const ALPHA = 0.35
var save_path: String = SAVE_PATH
var day: int = 1
var cash: int = 12000
var tier: int = 0
var locations: int = 1
var stock: Array = [5, 5, 5, 0, 0]
var prices: Array = PRICE.duplicate()
var forecast: Array = BASE.duplicate()
var before: Array = BASE.duplicate()
var last_observed: Array = [0, 0, 0, 0, 0]
var observed: Array = [0, 0, 0, 0, 0]
var orders: Array = []
var cursor: int = 0
var carry: int = -1
var selected: int = 0
var revenue: int = 0
var cogs: int = 0
var served: int = 0
var missed: int = 0
var last_profit: int = 0
var total_served: int = 0
var cashier: bool = false
var assistant: bool = false
var auto_stock: bool = false
var history: Array = []
var automation_log: Array = []
var last_automation: Array = []
var last_branch_revenue: int = 0
var save_error: String = ""

func _init() -> void:
	orders = make_orders(0)

func available() -> int:
	return mini(5, 3 + tier)

func event_index() -> int:
	return (day - 1) % EVENTS.size()

func make_orders(branch: int) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = day * 1009 + tier * 917 + branch * 173 + 31
	var weights: Array = [0, 1, 2]
	for i in range(3, available()):
		weights.append(i)
	match event_index():
		1:
			weights.append_array([2, 2, 2])
			if available() > 3:
				weights.append(3)
		2:
			weights.append_array([0, 0, 0])
		3:
			weights.append_array([1, 1])
			if available() > 4:
				weights.append(4)
	var result: Array = []
	var count: int = 6 + tier * 2 if branch == 0 else 5 + tier
	for i in range(count):
		var item: int = int(weights[rng.randi_range(0, weights.size() - 1)])
		var qty: int = 2 if rng.randf() < 0.45 else 1
		# Premium prices sometimes discourage the order; no customer timers.
		var budget: int = roundi(float(PRICE[item] * qty) * rng.randf_range(1.05, 1.40))
		result.append({"item": item, "qty": qty, "budget": budget})
	return result

func current() -> Dictionary:
	if cursor >= orders.size():
		return {}
	return orders[cursor]

func daily_cost() -> int:
	return EXPENSE[tier] + (locations - 1) * 500 + (300 if cashier else 0) + (250 if assistant else 0)

func reserve() -> int:
	return daily_cost() * 2

func buy_box(item: int) -> String:
	if carry != -1:
		return "Put the box on its shelf first."
	if item < 0 or item >= available():
		return "This product is locked."
	var cost: int = COST[item] * BOX_SIZE
	if cash < cost:
		return "Not enough cash for this delivery."
	cash -= cost
	carry = item
	save_game()
	return "Box collected: %s x%d. Take it to the matching shelf." % [NAMES[item], BOX_SIZE]

func put_box(item: int) -> String:
	if carry != item:
		return "Bring a matching delivery box here."
	stock[item] += BOX_SIZE
	carry = -1
	save_game()
	return "%s restocked (+%d)." % [NAMES[item], BOX_SIZE]

func change_price(item: int, delta: int) -> void:
	if item < 0 or item >= available():
		return
	prices[item] = clampi(int(prices[item]) + delta, int(COST[item]), int(PRICE[item]) * 2)
	save_game()

func can_sell(order: Dictionary) -> bool:
	if order.is_empty():
		return false
	var item: int = int(order.item)
	var qty: int = int(order.qty)
	return int(stock[item]) >= qty and int(prices[item]) * qty <= int(order.budget)

func record_order(order: Dictionary, sold: bool) -> int:
	var item: int = int(order.item)
	var qty: int = int(order.qty)
	observed[item] += qty
	if not sold:
		missed += 1
		return 0
	stock[item] -= qty
	var payment: int = int(prices[item]) * qty
	cash += payment
	revenue += payment
	cogs += int(COST[item]) * qty
	served += 1
	total_served += 1
	return payment

func checkout() -> String:
	var order: Dictionary = current()
	if order.is_empty():
		return "Queue complete. Visit the office to close the day."
	if int(stock[order.item]) < int(order.qty):
		return "Not enough %s. Restock or press F at the register to skip." % NAMES[order.item]
	if not can_sell(order):
		return "Above the customer's budget. Lower the shelf price or press F."
	var payment: int = record_order(order, true)
	cursor += 1
	save_game()
	return "Sale complete: +%s" % money(payment)

func skip_customer() -> String:
	var order: Dictionary = current()
	if order.is_empty():
		return "No customer waiting."
	record_order(order, false)
	cursor += 1
	save_game()
	return "Order skipped. Requested units still inform the forecast."

func money(cents: int) -> String:
	return "$%.2f" % (float(cents) / 100.0)

func recommended(item: int) -> int:
	# Forecast is network-wide units/day; target is a 25% safety buffer.
	return maxi(0, ceili(float(forecast[item]) * 1.25) - int(stock[item]))

func replenish() -> void:
	automation_log = []
	# Stock assistant buys forecast shortages, leaving one day of expenses.
	for i in range(available()):
		var wanted: int = recommended(i)
		var before_stock: int = int(stock[i])
		var budget: int = maxi(0, cash - daily_cost())
		var qty: int = mini(wanted, floori(float(budget) / float(COST[i])))
		cash -= qty * int(COST[i])
		stock[i] += qty
		automation_log.append({"item":i, "forecast":forecast[i], "before":before_stock, "wanted":wanted, "ordered":qty})

func close_day() -> String:
	if cursor < orders.size():
		return "Serve or skip the remaining customers first."
	if carry != -1:
		return "Put your delivery box away before closing."
	last_branch_revenue = 0
	for branch in range(1, locations):
		for order in make_orders(branch):
			last_branch_revenue += record_order(order, can_sell(order))
	var expenses: int = daily_cost()
	cash -= expenses
	last_profit = revenue - cogs - expenses
	before = forecast.duplicate()
	last_observed = observed.duplicate()
	for i in range(available()):
		forecast[i] = (1.0 - ALPHA) * float(forecast[i]) + ALPHA * float(observed[i])
	history.append({"day":day, "revenue":revenue, "profit":last_profit, "served":served, "missed":missed, "cost":expenses})
	if history.size() > 60:
		history.pop_front()
	last_automation = automation_log.duplicate(true)
	day += 1
	cursor = 0
	served = 0
	missed = 0
	revenue = 0
	cogs = 0
	observed = [0, 0, 0, 0, 0]
	orders = make_orders(0)
	automation_log = []
	if auto_stock and assistant:
		replenish()
	save_game()
	return "New day! Yesterday's profit: %s" % money(last_profit)

func upgrade_reason() -> String:
	if tier == FORMATS.size() - 1:
		return "Highest format reached. Open branches next."
	if day < UNLOCK_DAY[tier + 1]:
		return "Unlocks on day %d." % UNLOCK_DAY[tier + 1]
	if cash < int(UPGRADE[tier + 1]) + reserve():
		return "Need %s including reserve." % money(int(UPGRADE[tier + 1]) + reserve())
	return "Ready to upgrade."

func upgrade() -> String:
	if tier >= FORMATS.size() - 1 or day < UNLOCK_DAY[tier + 1] or cash < int(UPGRADE[tier + 1]) + reserve():
		return upgrade_reason()
	var old_available: int = available()
	cash -= int(UPGRADE[tier + 1])
	tier += 1
	for i in range(old_available, available()):
		stock[i] = 6 # Starter inventory bundled into the expansion cost.
	if tier == 4:
		locations = maxi(2, locations)
	save_game()
	return "Expanded to %s! New demand starts tomorrow." % FORMATS[tier]

func hire(role: String) -> String:
	if tier < 1:
		return "Upgrade to Small shop first."
	if role == "cashier":
		if cashier:
			return "Cashier is already hired."
		if cash < 1800 + reserve():
			return "Need $18 plus the reserve."
		cash -= 1800
		cashier = true
	else:
		if assistant:
			return "Stock assistant is already hired."
		if cash < 1200 + reserve():
			return "Need $12 plus the reserve."
		cash -= 1200
		assistant = true
	save_game()
	return "Employee hired. Wages count in daily expenses."

func branch() -> String:
	if tier < 4:
		return "Reach Retail chain first."
	if locations >= 5:
		return "All five locations are open!"
	if cash < 10000 + reserve():
		return "Need $100 plus the reserve."
	cash -= 10000
	locations += 1
	save_game()
	return "New branch opened! Shared inventory serves all locations."

func reset_learning() -> void:
	for i in range(BASE.size()):
		forecast[i] = float(BASE[i]) * locations
	before = forecast.duplicate()
	last_observed = [0,0,0,0,0]
	save_game()

func save_game() -> void:
	if save_path.is_empty():
		return
	var state = {"version":1, "day":day, "cash":cash, "tier":tier, "locations":locations, "stock":stock, "prices":prices, "forecast":forecast, "before":before, "last_observed":last_observed, "observed":observed, "orders":orders, "cursor":cursor, "carry":carry, "selected":selected, "revenue":revenue, "cogs":cogs, "served":served, "missed":missed, "last_profit":last_profit, "total_served":total_served, "cashier":cashier, "assistant":assistant, "auto_stock":auto_stock, "history":history, "automation_log":automation_log, "last_automation":last_automation, "last_branch_revenue":last_branch_revenue}
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		save_error = "Save failed: check disk permissions."
		return
	file.store_string(JSON.stringify(state))
	save_error = ""

func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or int(data.get("version", 0)) != 1:
		save_error = "Save unreadable; started fresh."
		return
	for key in ["stock", "prices", "forecast", "before", "last_observed", "observed"]:
		if not data.get(key) is Array or data[key].size() != 5:
			save_error = "Save incomplete; started fresh."
			return
	for key in ["orders", "history", "automation_log", "last_automation"]:
		if not data.get(key) is Array:
			save_error = "Save incomplete; started fresh."
			return
	for key in ["day", "cash", "tier", "locations", "cursor", "carry", "selected", "revenue", "cogs", "served", "missed", "last_profit", "total_served", "last_branch_revenue"]:
		set(key, int(data.get(key, get(key))))
	for key in ["stock", "prices", "forecast", "before", "last_observed", "observed", "orders", "history", "automation_log", "last_automation"]:
		set(key, data[key])
	# JSON numbers load as floats. Normalize quantities to ints.
	for i in range(5):
		stock[i] = int(stock[i])
		prices[i] = int(prices[i])
		observed[i] = int(observed[i])
		last_observed[i] = int(last_observed[i])
	for order in orders:
		order.item = int(order.item)
		order.qty = int(order.qty)
		order.budget = int(order.budget)
	cashier = bool(data.get("cashier", false))
	assistant = bool(data.get("assistant", false))
	auto_stock = bool(data.get("auto_stock", false))
