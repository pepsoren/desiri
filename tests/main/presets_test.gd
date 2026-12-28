extends Node
## The card presets: the rules they keep, what a bad or an old file becomes, and the heroes page that edits
## them. Headless.

const Presets := preload("res://ui/presets.gd")
const Cards := preload("res://abilities/cards.gd")
const Shop := preload("res://main/shop.gd")
const Page := preload("res://ui/heroes_page.gd")
const Heroes := preload("res://main/heroes_link.gd")

const DIR := "user://presets_test/"

var failed := 0
var passed := 0


class Fake extends Node:
	signal happened(e: Dictionary) # the shop listens for it
	var shop: Node


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	passed += int(ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func made() -> Presets:
	var p := Presets.new()
	p.path = DIR + "presets.json"
	p.old_path = DIR + "cards.json"
	return p


func write(file: String, text: String) -> void:
	var f := FileAccess.open(DIR + file, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func wipe() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))


func _ready() -> void:
	get_tree().create_timer(60).timeout.connect(func() -> void: get_tree().quit(1))
	wipe()
	_rules()
	_files()
	await _page()
	wipe()
	print("presets: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


func _rules() -> void:
	print("== rules")
	var p := made()
	p.path = ""
	var ready := Cards.ready_made("ines")
	check(p.of("ines").size() == 1 and p.points("ines") == ready, "a hero starts with one ready preset")
	while p.add("ines") >= 0:
		pass
	check(p.of("ines").size() == Presets.MOST, "no more than %d" % Presets.MOST)
	check(p.copy("ines", 0) == -1, "nor by copying")
	var names := p.of("ines").map(func(q: Dictionary) -> String: return q.name)
	var once := {}
	for n: String in names:
		once[n] = true
	check(once.size() == names.size(), "every name its own")
	p.set_start("ines", 2)
	p.use("ines", 4)
	check(p.current("ines") == 4 and p.start_of("ines") == 2, "one picked for the match, one marked to start with")
	p.remove("ines", 0)
	check(p.start_of("ines") == 1 and p.current("ines") == 3, "deleting one before them moves both along")
	p.forget_used()
	check(p.current("ines") == 1, "a new match starts on the marked one")
	while p.remove("ines", 0):
		pass
	check(p.of("ines").size() == 1 and p.current("ines") == 0 and p.start_of("ines") == 0, "the last one stays")
	check(p.rename("ines", 0, "  Long\n\tshots   and more than fits  ") and p.name_of("ines").length() <= Presets.NAME, "a name is cut to size")
	check(not p.name_of("ines").contains("\n"), "and has no line breaks")
	check(not p.rename("ines", 0, "   "), "an empty name is refused")
	var before := p.points("ines")
	check(not p.set_points("ines", 0, PackedByteArray([4, 4, 4, 4, 4, 4, 4, 4])), "points past the rules are refused")
	check(not p.set_points("ines", 9, ready) and p.points("ines") == before, "and so is a preset that is not there")

	for found: Variant in [[4, 4, 4, 4, 4, 4, 4, 4], [1, 1, 1, 1, 1, 1, 1, 1], [200, -3, 4, 4, 4, 0, 0, 0],
			[NAN, INF, "x", null, {}, 2], {}, {"no_such_card": 4}, null, "all of them", 7, []]:
		var out := Presets.repair("ines", found)
		check(Cards.legal("ines", out), "repaired to something playable: %s -> %s" % [found, out])


func _files() -> void:
	print("== files")
	wipe()
	var p := made()
	p.load_file()
	check(p.heroes().is_empty() and not FileAccess.file_exists(p.path), "nothing there: nothing written")
	p.add("ines")
	p.rename("ines", 1, "Far")
	p.set_points("ines", 1, PackedByteArray([4, 4, 4, 0, 0, 0, 0, 0]))
	p.set_start("ines", 1)
	p.save()
	var again := made()
	again.load_file()
	check(again.name_of("ines", 1) == "Far" and again.points("ines", 1) == p.points("ines", 1) and again.start_of("ines") == 1, "saved and read back")
	check(not FileAccess.file_exists(p.path + ".new"), "no half file left")

	var key: String = Cards.list("ines")[2].key
	write("presets.json", JSON.stringify({"version": 9, "heroes": {
		"somebody_new": {"start": 0, "presets": [{"name": "Theirs", "cards": {"x": 1}}]},
		"ines": {"start": 40, "presets": [{"name": 5, "cards": {key: 9, "gone_card": 4}}, "rubbish", {"cards": [4, 4, 4, 4, 4]}]},
		"sunday": {"presets": []},
		"morra": 3}}))
	again = made()
	again.load_file()
	check(again.of("ines").size() == 2 and again.points("ines", 0)[2] == Cards.MOST, "a card is found by its name, too many points are trimmed")
	check(Cards.legal("ines", again.points("ines", 1)) and again.start_of("ines") == 1, "a preset past the rules is repaired, a start out of reach is pulled in")
	check(again.of("sunday").size() == 1 and again.of("morra").size() == 1, "a hero with nothing usable gets the ready one")
	again.save()
	check(FileAccess.get_file_as_string(again.path).contains("somebody_new"), "a hero this version does not know is kept")

	write("presets.json", "{ not json")
	again = made()
	again.load_file()
	check(again.of("ines").size() == 1, "a broken file is not the end")
	check(FileAccess.file_exists(again.path + ".broken"), "and is set aside, not thrown away")

	wipe()
	write("cards.json", JSON.stringify({"ines": [4, 4, 4, 0, 0, 0, 0, 0], "sunday": [9, 9, 9, 9, 9, 9, 9, 9], "nobody": [1]}))
	again = made()
	again.load_file()
	check(again.name_of("ines") == "Mine" and again.points("ines") == PackedByteArray([4, 4, 4, 0, 0, 0, 0, 0]), "the set saved before there were presets is carried over")
	check(Cards.legal("sunday", again.points("sunday")), "and repaired where it has to be")
	check(FileAccess.file_exists(again.path), "and saved the new way")


func _page() -> void:
	print("== the page")
	wipe()
	var game := Fake.new()
	game.shop = Shop.new()
	game.shop.file = DIR + "presets.json"
	game.shop.game = game
	game.add_child(game.shop)
	add_child(game)
	game.shop.load_file()
	var page: Page = Page.new()
	page.game = game
	page.size = Vector2(1920, 1080)
	add_child(page)
	page.open()
	await get_tree().process_frame
	check(page.tiles.size() == Heroes.list().size(), "a tile for every hero")
	var fine := true
	for info: Dictionary in Heroes.list():
		page.look(info.key)
		await get_tree().process_frame
		fine = fine and page.list.item_count == 1 and page.abilities[0].visible and page.delete_button.disabled and page.start_button.disabled
	check(fine, "each shows its abilities and its one preset, nothing to delete or mark")

	page.look("ines")
	var store: Presets = game.shop.presets
	page.make()
	check(page.list.item_count == 2 and page.list.selected == 1, "new: made and looked at")
	page.take_point(0)
	check(store.points("ines")[0] == Cards.ready_made("ines")[0] - 1 or Cards.ready_made("ines")[0] == 0, "a point taken off")
	for i in Cards.COUNT:
		for n in 6:
			page.add_point(i)
	check(Cards.legal("ines", store.points("ines")), "points go on only as far as the rules let them")
	page.mark_start()
	page.rename()
	page.name_field.text = "Close"
	page.name_field.text_submitted.emit("Close")
	check(store.name_of("ines") == "Close" and page.list.get_item_text(1).begins_with("Close"), "renamed")
	page.duplicate_preset()
	check(page.list.item_count == 3 and store.points("ines", 2) == store.points("ines", 1), "copied")
	page.delete()
	check(page.list.item_count == 3 and page.delete_button.word == "sure?", "delete asks first")
	page.delete()
	check(page.list.item_count == 2, "and the second press deletes")
	page.show_preset(0)
	check(game.shop.mine("ines") == store.points("ines", 0), "the one looked at is the one in use while here")
	page.close()
	check(game.shop.mine("ines") == store.points("ines", 1), "closed: back on the one marked to start with")
	var read := made()
	read.load_file()
	check(read.of("ines").size() == 2 and read.start_of("ines") == 1 and read.name_of("ines", 1) == "Close", "all of it is on disk")
