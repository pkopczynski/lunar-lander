extends "res://tests/scene_test.gd"
# The event timer: Market events come on their own. A New career draws its first 3 to 5 minutes of
# world time in, and each later draw comes 6 to 12 minutes after the previous drawn event ends. Its
# time stands still while the Office or the Title screen shows, and CONTINUE brings it back.
# `start_over()` holds the timer off (`quiet_market()`), so these tests start their own Career.


func test_a_new_career_meets_its_first_market_event_three_to_five_minutes_in() -> void:
	await new_career_as_played()
	await choose_ship()
	await seconds(3 * 60.0 - 2.0)
	check(market().event_headlines().is_empty(), "no event should come before 3 minutes, under way %s" % market().event_headlines())
	await seconds(2 * 60.0 + 2.0)
	var headlines := market().event_headlines()
	check(headlines.size() == 1, "one event should have come by 5 minutes, under way %s" % headlines)
	if headlines.size() == 1:
		check(EventPool.named(headlines[0]).drawable(), "the timer should draw a drawable entry, got %s" % headlines[0])
		check(market().last_drawn == EventPool.named(headlines[0]), "the timer's pick should be the last entry drawn")


func test_the_next_market_event_comes_six_to_twelve_minutes_after_the_drawn_one_ends() -> void:
	await choose_ship()
	market().reseed(3)
	var drawn := market().fire_next()
	check(drawn != null, "the draw should find an entry")
	# Its 2-minute rise, 6 to 10 minutes held and 8-minute fade: 16 to 20 minutes under way. Its
	# Follow-ups, if any come, run apart from the timer, so only drawn (drawable) entries count here.
	await seconds(16 * 60.0 - 2.0)
	var waited := 16 * 60.0 - 2.0
	while not drawn_under_way().is_empty() and waited < 20 * 60.0 + 2.0:
		await seconds(1.0)
		waited += 1.0
	check(drawn_under_way().is_empty(), "the drawn event should have ended, under way %s" % [drawn_under_way()])
	await seconds(6 * 60.0 - 3.0)
	check(drawn_under_way().is_empty(), "no event should be drawn within 6 minutes of the last one ending, under way %s"
		% [drawn_under_way()])
	await seconds(6 * 60.0 + 3.0)
	var headlines := drawn_under_way()
	check(headlines.size() == 1, "one event should have been drawn within 12 minutes of the last one ending, under way %s" % [headlines])
	if headlines.size() == 1:
		check(headlines[0] != drawn.headline, "the timer should never draw %s twice in a row" % drawn.headline)


# The events under way that a draw can pick (not Follow-up-only entries), oldest first.
func drawn_under_way() -> Array:
	return Array(market().event_headlines()).filter(
		func(headline: String) -> bool: return EventPool.named(headline).drawable())


func test_the_timer_stands_still_while_the_office_shows() -> void:
	await new_career_as_played()
	check(office().showing, "a New career should open on the Office")
	await seconds(6 * 60.0)
	check(market().event_headlines().is_empty(), "no event should come while the Office shows, under way %s" % market().event_headlines())
	await choose_ship()
	await seconds(3 * 60.0 - 2.0)
	check(market().event_headlines().is_empty(), "the first event should still be 3 to 5 minutes of flying away, under way %s"
		% market().event_headlines())
	await seconds(2 * 60.0 + 2.0)
	check(market().event_headlines().size() == 1, "the first event should come within 5 minutes of flying, under way %s"
		% market().event_headlines())


func test_continue_brings_back_the_timers_next_draw() -> void:
	await new_career_as_played()
	await choose_ship()
	await seconds(60.0)
	await dock_in_spot()
	var next_draw := market().next_draw
	market().changed.emit()
	await frames(2)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check_near(market().next_draw, next_draw, 0.001, "CONTINUE should bring back the timer's next draw")
	await choose_ship()
	await seconds(next_draw - market().world_time - 2.0)
	check(market().event_headlines().is_empty(), "no event should come before the restored draw, under way %s" % market().event_headlines())
	await seconds(3.0)
	check(market().event_headlines().size() == 1, "the restored draw should bring an event, under way %s" % market().event_headlines())


func test_a_version_4_save_meets_its_first_market_event_three_to_five_minutes_after_loading() -> void:
	await plant_save(JSON.stringify({"version": 4, "economy": {"balance": 31000},
		"market": {"world_time": 5000.0}}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await choose_ship()
	await seconds(3 * 60.0 - 2.0)
	check(market().event_headlines().is_empty(), "no event should come before 3 minutes, under way %s" % market().event_headlines())
	await seconds(2 * 60.0 + 2.0)
	check(market().event_headlines().size() == 1, "the first event should come by 5 minutes, under way %s" % market().event_headlines())


# NEW CAREER on a fresh scene without a save, as start_over() does but leaving the Market (and its
# event timer) as the New career set it up.
func new_career_as_played() -> void:
	await clear_saves()
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
