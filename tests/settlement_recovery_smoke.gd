extends SceneTree

class SaveFailsOnce extends CampaignContinueStore:
	var armed := false
	var attempts: Array[Dictionary] = []

	func save_snapshot(snapshot: Dictionary) -> Error:
		attempts.append(snapshot.duplicate(true))
		if armed:
			return ERR_CANT_CREATE
		return super.save_snapshot(snapshot)


class ClearFailsOnce extends CampaignContinueStore:
	var fail_next := true

	func clear_snapshot() -> Error:
		if fail_next:
			fail_next = false
			return ERR_CANT_CREATE
		return super.clear_snapshot()


var _paths: Array[String] = []
var _main = null


func _initialize() -> void:
	call_deferred(&"_run_test")


func _run_test() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		_fail("settlement recovery timed out")
	)
	var prefix := "res://test_output/settlement_recovery_%d_" % Time.get_ticks_usec()
	if not await _banked_once_on_next_launch(prefix):
		return
	if not await _chapter_two_recompute_banks_once(prefix):
		return
	if not await _last_room_writes_one_recoverable_terminal(prefix):
		return
	if not await _same_seed_can_settle_two_new_runs(prefix):
		return
	if not await _progress_write_failure_can_retry(prefix):
		return
	if not await _seal_failure_keeps_the_run_and_blocks_a_new_one(prefix):
		return
	if not await _clear_failure_does_not_bank_twice(prefix):
		return
	_cleanup()
	print("settlement_recovery_smoke: PASS")
	quit(0)


func _banked_once_on_next_launch(prefix: String) -> bool:
	var continue_path := prefix + "chapter1.json"
	var progress_path := prefix + "chapter1_progress.json"
	var telemetry_path := prefix + "chapter1_telemetry.json"
	_track(continue_path)
	_track(progress_path)
	_track(telemetry_path)
	var telemetry := RunTelemetry.new(telemetry_path)
	telemetry.begin_run(42, "普通", WeaponCatalog.SWORD)
	telemetry.begin_room(4, &"fixture", "回归房间", "回归")
	if not _write_snapshot(continue_path, _chapter_one_sealed()):
		return false
	_main = _boot(continue_path, progress_path, telemetry_path)
	if not _expect_bank(_main, 4, 0, "42:3:defeat", "补记"):
		return false
	if FileAccess.file_exists(continue_path):
		return _fail_bool("Sealed chapter-one continue file was not consumed")
	var history: Array = _main._telemetry.get_history()
	if history.size() != 1 or str(history[0].result_reason) != "forge_heat" or history[0].deaths.size() != 1:
		return _fail_bool("Recovered defeat should preserve its death reason and record a single death")
	_release_main()
	await process_frame
	if not _write_snapshot(continue_path, _chapter_one_sealed()):
		return false
	_main = _boot(continue_path, progress_path, telemetry_path)
	if _main._progression.get_meta_shards() != 4 or _main._progression.get_runs_completed() != 0:
		return _fail_bool("Opening the same sealed defeat banked it a second time")
	if FileAccess.file_exists(continue_path):
		return _fail_bool("Already-banked continue file was left in the story slot")
	var subtitle := str(_main._entry_subtitle.text)
	if subtitle.contains("补记") or subtitle.contains("尚未写入"):
		return _fail_bool("Already-banked settlement presented itself as a new reward")
	_release_main()
	await process_frame
	return true


func _chapter_two_recompute_banks_once(prefix: String) -> bool:
	var continue_path := prefix + "chapter2.json"
	var progress_path := prefix + "chapter2_progress.json"
	var telemetry_path := prefix + "chapter2_telemetry.json"
	_track(continue_path)
	_track(progress_path)
	_track(telemetry_path)
	if not _write_snapshot(continue_path, _chapter_two_sealed()):
		return false
	_main = _boot(continue_path, progress_path, telemetry_path)
	if not _expect_bank(_main, 19, 1, "81:2:victory", "补记"):
		return false
	if _main._progression.get_bosses_defeated() != 1:
		return _fail_bool("Recovered victory did not record the boss")
	if FileAccess.file_exists(continue_path):
		return _fail_bool("Sealed chapter-two continue file was not consumed")
	_release_main()
	await process_frame
	if not _write_snapshot(continue_path, _chapter_two_sealed()):
		return false
	_main = _boot(continue_path, progress_path, telemetry_path)
	if _main._progression.get_meta_shards() != 19 or _main._progression.get_runs_completed() != 1:
		return _fail_bool("Opening the same sealed victory banked it a second time")
	_release_main()
	await process_frame
	return true


func _same_seed_can_settle_two_new_runs(prefix: String) -> bool:
	var continue_path := prefix + "same_seed.json"
	var progress_path := prefix + "same_seed_progress.json"
	var telemetry_path := prefix + "same_seed_telemetry.json"
	_track(continue_path)
	_track(progress_path)
	_track(telemetry_path)
	var prior_id := ""
	for expected in [7, 14]:
		_main = _boot(continue_path, progress_path, telemetry_path)
		_main._run_seed = 542
		_main._run_number = 1
		_main._run_shards = 7
		_main._bank_run_progress(false)
		var current_id: String = _main._progression.get_last_settlement_id()
		if _main._settlement_retry_required or current_id.length() != 32 or current_id == prior_id or _main._progression.get_meta_shards() != expected:
			return _fail_bool("A freshly started run lost its settlement by reusing a route seed")
		prior_id = current_id
		_release_main()
		await process_frame
	return true


func _last_room_writes_one_recoverable_terminal(prefix: String) -> bool:
	var continue_path := prefix + "portal.json"
	var progress_path := prefix + "portal_progress.json"
	var telemetry_path := prefix + "portal_telemetry.json"
	_track(continue_path)
	_track(progress_path)
	_track(telemetry_path)
	var store := SaveFailsOnce.new(continue_path, true, "")
	var open_snapshot := _chapter_two_sealed()
	open_snapshot.completed = false
	open_snapshot.erase("settlement_outcome")
	open_snapshot.campaign.erase("outcome")
	if store.save_snapshot(open_snapshot) != OK:
		return _fail_bool("Could not prepare a playable room 40")
	_main = _boot(continue_path, progress_path, telemetry_path)
	current_scene = _main
	_main._continue_store = store
	_main._telemetry.begin_run(81, "普通", WeaponCatalog.SWORD)
	set_meta(&"campaign_runtime", {"progression": _main._progression, "telemetry": _main._telemetry, "save_enabled": true})
	if not _main._continue_saved_run():
		return _fail_bool("Title could not open the room-40 checkpoint")
	for frame in range(4):
		await process_frame
	var journey := current_scene
	if not is_instance_valid(journey) or not journey.scene_file_path.ends_with("Chapter2Journey.tscn"):
		return _fail_bool("Title did not reach Chapter2Journey")
	journey.overseer.defeat()
	journey.overseer._physics_process(2.0)
	await process_frame
	store.attempts.clear()
	store.armed = true
	journey.player.position = journey.EXIT_POSITION
	if not journey.try_exit() or not journey.return_panel.visible or not store.can_resume():
		return _fail_bool("Failed terminal write did not keep the story slot and show a retry")
	if store.attempts.size() != 1 or store.attempts[0].get("settlement_outcome") != "victory":
		return _fail_bool("Exiting the boss arena wrote an incomplete terminal before the actual result")
	store.armed = false
	var retry_button := journey.return_panel.get_child(0) as Button
	retry_button.pressed.emit()
	var sealed := store.get_snapshot()
	if store.attempts.size() != 2 or store.can_resume() or str(sealed.settlement_id).length() != 32:
		return _fail_bool("The retry button did not write a recoverable terminal")
	for frame in range(4):
		await process_frame
	_main = current_scene
	if not _main._flow_state.run_complete or _main._progression.get_meta_shards() != 29 or FileAccess.file_exists(continue_path):
		return _fail_bool("The retried boss portal did not settle its 21 earned shards and 8 bonus shards")
	current_scene = null
	_release_main()
	await process_frame
	return true


func _progress_write_failure_can_retry(prefix: String) -> bool:
	var continue_path := prefix + "retry.json"
	var blocker := prefix + "blocker"
	var bad_progress := blocker + "/progress.json"
	var good_progress := prefix + "retry_progress.json"
	var telemetry_path := prefix + "retry_telemetry.json"
	_track(continue_path)
	_track(blocker)
	_track(bad_progress)
	_track(good_progress)
	_track(telemetry_path)
	var blocker_file := FileAccess.open(blocker, FileAccess.WRITE)
	if blocker_file == null:
		return _fail_bool("Could not create the progress-write blocker")
	blocker_file.store_string("blocked")
	blocker_file.flush()
	blocker_file = null
	if not _write_snapshot(continue_path, _chapter_one_sealed()):
		return false
	_main = _boot(continue_path, bad_progress, telemetry_path)
	if not _main._settlement_retry_required or not FileAccess.file_exists(continue_path):
		return _fail_bool("A failed progression write did not keep the sealed continue file")
	if _main._progression.get_meta_shards() != 0:
		return _fail_bool("A failed progression write left shards in memory")
	if not str(_main._entry_subtitle.text).contains("尚未写入"):
		return _fail_bool("The title did not offer a retry after the progression write failed")
	var progress := ProgressionStore.new(good_progress)
	progress.load_progress()
	_main._progression = progress
	_main._start_button.pressed.emit()
	if _main._settlement_retry_required or progress.get_meta_shards() != 4:
		return _fail_bool("Retry after a progression write failure did not bank the sealed run")
	if progress.get_last_settlement_id() != "42:3:defeat" or FileAccess.file_exists(continue_path):
		return _fail_bool("Retry did not consume the continue file after banking")
	_release_main()
	await process_frame
	return true


func _seal_failure_keeps_the_run_and_blocks_a_new_one(prefix: String) -> bool:
	for existing_snapshot in [false, true]:
		if not await _retry_after_seal_failure(prefix + str(existing_snapshot) + "_", existing_snapshot):
			return false
	return true


func _retry_after_seal_failure(prefix: String, existing_snapshot: bool) -> bool:
	var continue_path := prefix + "seal.json"
	var progress_path := prefix + "seal_progress.json"
	var telemetry_path := prefix + "seal_telemetry.json"
	_track(continue_path)
	_track(progress_path)
	_track(telemetry_path)
	_main = _boot(continue_path, progress_path, telemetry_path)
	var store := SaveFailsOnce.new(continue_path, true, "")
	if existing_snapshot:
		var open_snapshot := _chapter_one_sealed()
		open_snapshot.completed = false
		open_snapshot.erase("settlement_outcome")
		open_snapshot.erase("settlement_id")
		if store.save_snapshot(open_snapshot) != OK:
			return _fail_bool("Could not prepare an unsealed continue snapshot")
	store.armed = true
	_main._continue_store = store
	_main._run_seed = 42
	_main._run_number = 3
	_main._run_shards = 4
	if not _main._bank_run_progress(false).is_empty() or not _main._settlement_retry_required:
		return _fail_bool("A failed seal did not stay retryable")
	if store.has_snapshot() != existing_snapshot or FileAccess.file_exists(continue_path) != existing_snapshot:
		return _fail_bool("A failed seal changed the continue snapshot")
	_main._clear_continue_snapshot()
	if store.has_snapshot() != existing_snapshot:
		return _fail_bool("Clearing continue data discarded the previous usable checkpoint")
	if _main._continue_saved_run():
		return _fail_bool("A pending settlement still allowed the story slot to resume")
	_main._start_new_run()
	if _main._run_number != 3 or _main._run_shards != 4:
		return _fail_bool("Starting a new run discarded an unbanked settlement")
	store.armed = false
	_main._retry_pending_settlement()
	if _main._settlement_retry_required or _main._progression.get_meta_shards() != 4:
		return _fail_bool("Retry after a seal failure did not bank the run")
	if store.has_snapshot() or FileAccess.file_exists(continue_path) or _main._progression.get_last_settlement_id().length() != 32:
		return _fail_bool("Retry after a seal failure left the story slot open")
	_main._bank_run_progress(false)
	if _main._progression.get_meta_shards() != 4 or _main._settlement_retry_required:
		return _fail_bool("Banking the same run again added shards")
	_release_main()
	await process_frame
	return true


func _clear_failure_does_not_bank_twice(prefix: String) -> bool:
	var continue_path := prefix + "clear.json"
	var progress_path := prefix + "clear_progress.json"
	var telemetry_path := prefix + "clear_telemetry.json"
	_track(continue_path)
	_track(progress_path)
	_track(telemetry_path)
	_main = _boot(continue_path, progress_path, telemetry_path)
	var store := ClearFailsOnce.new(continue_path, true, "")
	if store.save_snapshot(_chapter_one_sealed()) != OK:
		return _fail_bool("Could not prepare a sealed snapshot whose close will fail")
	var progress := ProgressionStore.new(progress_path)
	progress.load_progress()
	_main._continue_store = store
	_main._progression = progress
	_main._recover_pending_settlement()
	if progress.get_meta_shards() != 4 or not _main._settlement_retry_required or not store.has_snapshot():
		return _fail_bool("A failed continue close did not keep the banked settlement retryable")
	_main._retry_pending_settlement()
	if _main._settlement_retry_required or progress.get_meta_shards() != 4 or store.has_snapshot():
		return _fail_bool("Retry after a failed continue close banked the run again or left the slot open")
	_release_main()
	await process_frame
	return true


func _boot(continue_path: String, progress_path: String, telemetry_path: String):
	var main := (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	main.save_enabled = true
	main.continue_save_path = continue_path
	main.progress_save_path = progress_path
	main.telemetry_save_path = telemetry_path
	root.add_child(main)
	return main


func _expect_bank(main, shards: int, runs: int, settlement_id: String, notice: String) -> bool:
	var progress: ProgressionStore = main._progression
	if progress.get_meta_shards() != shards or progress.get_runs_completed() != runs:
		return _fail_bool("Recovered bank was %d shards / %d runs, expected %d / %d" % [
			progress.get_meta_shards(), progress.get_runs_completed(), shards, runs,
		])
	if progress.get_last_settlement_id() != settlement_id:
		return _fail_bool("Recovered settlement id was %s" % progress.get_last_settlement_id())
	if not str(main._entry_subtitle.text).contains(notice):
		return _fail_bool("Title did not report the recovered settlement")
	return true


func _write_snapshot(path: String, snapshot: Dictionary) -> bool:
	var store := CampaignContinueStore.new(path, true, "")
	if store.save_snapshot(snapshot) != OK:
		return _fail_bool("Could not write the settlement fixture %s" % path)
	return true


func _chapter_one_sealed() -> Dictionary:
	return {
		"version": 1,
		"seed": 42,
		"room_index": 3,
		"room_sequence": [0, 1, 2, 3],
		"encounter_sequence": [0, 0, 0, 0],
		"upgrade_counts": {},
		"weapon_id": String(WeaponCatalog.SWORD),
		"run_number": 3,
		"run_shards": 4,
		"completed": true,
		"settlement_outcome": "defeat",
		"settlement_cause": "forge_heat",
		"settlement_id": "42:3:defeat",
	}


func _chapter_two_sealed() -> Dictionary:
	return {
		"version": 1,
		"chapter": 2,
		"room_index": 19,
		"weapon_id": String(WeaponCatalog.SWORD),
		"health": 40,
		"max_health": 100,
		"gold": 10,
		"upgrade_counts": {},
		"claimed": {},
		"branches": {},
		"cooling_room": -1,
		"completed": true,
		"settlement_outcome": "victory",
		"campaign": {
			"seed": 81,
			"difficulty": 1,
			"lives": 1,
			"run_shards": 11,
			"run_number": 2,
			"outcome": "victory",
		},
	}


func _track(path: String) -> void:
	_remember(path)
	_remember(path + ".tmp")
	_remember(path + ".bak")


func _remember(path: String) -> void:
	if not _paths.has(path):
		_paths.append(path)


func _release_main() -> void:
	if is_instance_valid(_main):
		_main.free()
	_main = null


func _cleanup() -> void:
	_release_main()
	for path in _paths:
		var absolute: String = ProjectSettings.globalize_path(String(path))
		if FileAccess.file_exists(absolute):
			DirAccess.remove_absolute(absolute)


func _fail(message: String) -> void:
	push_error(message)
	_cleanup()
	quit(1)


func _fail_bool(message: String) -> bool:
	_fail(message)
	return false
