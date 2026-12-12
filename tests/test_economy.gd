extends SceneTree

const Economy = preload("res://scripts/economy.gd")
var failures: int = 0
var checks: int = 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func fresh():
	var g = Economy.new()
	g.save_path = ""
	return g

func _initialize() -> void:
	var g = fresh()
	check(g.cash == 12000 and g.day == 1 and g.orders.size() == 6, "new game")
	var old_cash: int = g.cash
	var old_stock: int = g.stock[0]
	g.buy_box(0)
	check(g.cash == old_cash - Economy.COST[0] * 6 and g.carry == 0 and g.stock[0] == old_stock, "delivery charged once; not yet stocked")
	g.buy_box(1)
	check(g.carry == 0 and g.cash == old_cash - Economy.COST[0] * 6, "cannot buy while carrying")
	g.put_box(1)
	check(g.carry == 0 and g.stock[1] == 5, "wrong shelf rejected")
	g.put_box(0)
	check(g.carry == -1 and g.stock[0] == old_stock + 6, "correct shelf receives box")
	var order: Dictionary = g.current()
	var item: int = order.item
	var qty: int = order.qty
	old_cash = g.cash
	old_stock = g.stock[item]
	g.checkout()
	check(g.cursor == 1 and g.cash == old_cash + g.prices[item]*qty and g.stock[item] == old_stock-qty and g.observed[item] == qty, "sale credited once and observed")
	var blocked_day: int = g.day
	g.close_day()
	check(g.day == blocked_day, "cannot close before queue finishes")
	order = g.current()
	item = int(order.item)
	old_cash = g.cash
	g.stock[item] = 0
	var old_cursor: int = g.cursor
	g.checkout()
	check(g.cursor == old_cursor and g.cash == old_cash, "unavailable order rejected without charge")
	var old_observed: int = g.observed[item]
	g.skip_customer()
	check(g.cursor == old_cursor+1 and g.observed[item] == old_observed+int(order.qty), "missed demand counted")
	while not g.current().is_empty():
		g.skip_customer()
	var demand: Array = g.observed.duplicate()
	var expected_profit: int = g.revenue-g.cogs-g.daily_cost()
	old_cash = g.cash
	var cost: int = g.daily_cost()
	g.close_day()
	check(g.day == 2 and g.cash == old_cash-cost and g.last_profit == expected_profit, "close day does not double-count manual sales")
	check(is_equal_approx(g.forecast[0], 0.65*2.0+0.35*float(demand[0])) and g.last_observed == demand, "forecast follows EMA")
	old_cash = g.cash
	g.reset_learning()
	check(g.forecast == Economy.BASE and g.cash == old_cash and g.day == 2, "reset preserves economy")
	g.upgrade()
	check(g.tier == 0, "upgrade locked before day three")
	g.day = 3
	g.upgrade()
	check(g.tier == 1 and g.available() == 4 and g.stock[3] == 6, "upgrade unlocks juice shelf")
	g.hire("cashier")
	g.hire("assistant")
	check(g.cashier and g.assistant and g.daily_cost() == Economy.EXPENSE[1]+550, "employee wages included")
	g.auto_stock = true
	g.stock[0] = 0
	g.forecast[0] = 10.0
	g.cash = g.daily_cost()+Economy.COST[0]*2
	g.replenish()
	check(g.stock[0] == 2 and g.cash == g.daily_cost() and g.automation_log[0].wanted == 13, "automation preserves expense reserve")
	g = fresh()
	g.tier = 4
	g.locations = 2
	g.cash = 100000
	g.branch()
	check(g.locations == 3 and g.cash == 90000, "branch purchases count locations separately")
	g.save_path = "user://retail_cozy_test.json"
	g.carry = 2
	g.save_game()
	var loaded = Economy.new()
	loaded.save_path = g.save_path
	loaded.load_game()
	check(loaded.cash == g.cash and loaded.carry == 2 and loaded.locations == 3 and loaded.orders == g.orders, "save round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
