extends "res://tests/scene_test.gd"
# The HUD's News line: when a Market event starts, the HUD shows NEWS and its headline along the
# bottom for Hud.NEWS_TIME, so the pilot hears of it in flight without docking.

const Hud := preload("res://hud.gd")


func test_an_event_starting_in_flight_shows_its_headline_along_the_bottom() -> void:
	await choose_ship()
	await undock()
	check(hud().news_text() == "", "no News line before any event, shows %s" % hud().news_text())
	market().fire_named("CAVE-IN AT THE MINE")
	await frames(1)
	check(hud().news_text() == "NEWS  CAVE-IN AT THE MINE", "the HUD should show the headline, shows %s" % hud().news_text())


func test_the_news_line_lasts_six_seconds() -> void:
	await choose_ship()
	await undock()
	market().fire_named("SOLAR STORM")
	await seconds(Hud.NEWS_TIME - 0.1)
	check(hud().news_text() == "NEWS  SOLAR STORM", "the line should still show just before %s s, shows %s"
		% [Hud.NEWS_TIME, hud().news_text()])
	await seconds(0.2)
	check(hud().news_text() == "", "the line should be gone after %s s, shows %s" % [Hud.NEWS_TIME, hud().news_text()])


func test_newer_news_replaces_the_line_and_shows_for_the_whole_time() -> void:
	await choose_ship()
	await undock()
	market().fire_named("SOLAR STORM")
	await seconds(Hud.NEWS_TIME / 2.0)
	market().fire_named("CAVE-IN AT THE MINE")
	await frames(1)
	check(hud().news_text() == "NEWS  CAVE-IN AT THE MINE", "the newer headline should replace the line, shows %s"
		% hud().news_text())
	await seconds(Hud.NEWS_TIME - 0.1)
	check(hud().news_text() == "NEWS  CAVE-IN AT THE MINE", "the newer line should get its own %s s, shows %s"
		% [Hud.NEWS_TIME, hud().news_text()])


func test_an_event_from_the_tester_panel_shows_once_the_panel_closes() -> void:
	await choose_ship()
	await undock()
	await choose_tester_option("NEXT MARKET EVENT")
	var headline: String = market().news_headlines()[0]
	await seconds(Hud.NEWS_TIME)
	await close_tester_panel()
	check(hud().news_text() == "NEWS  " + headline, "the line should wait behind the panel, shows %s" % hud().news_text())
	await seconds(Hud.NEWS_TIME - 0.1)
	check(hud().news_text() == "NEWS  " + headline, "the line should show its whole time once the panel closes, shows %s"
		% hud().news_text())


func test_an_event_the_timer_draws_shows_on_the_hud() -> void:
	await choose_ship()
	await undock()
	market().next_draw = market().world_time + 0.5
	await seconds(1.0)
	var headlines := market().news_headlines()
	check(headlines.size() == 1, "the timer should have drawn one event, News %s" % headlines)
	if headlines.size() == 1:
		check(hud().news_text() == "NEWS  " + headlines[0], "the HUD should show the drawn event, shows %s" % hud().news_text())
