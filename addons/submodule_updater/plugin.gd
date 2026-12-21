@tool
extends EditorPlugin
## Submodule Updater: when the project opens, updates its git submodules (your
## addons) to their latest version in the background. Also available any time
## from Project > Tools > Update addons (git submodules).
##
## Turn it off by disabling it in Project > Project Settings > Plugins.

const _Core := preload("updater_core.gd")
const _MENU := "Update addons (git submodules)"

var _thread: Thread


func _enter_tree() -> void:
	add_tool_menu_item(_MENU, _start)
	if _should_run_on_open():
		_start.call_deferred()


func _exit_tree() -> void:
	remove_tool_menu_item(_MENU)
	if _thread:
		_thread.wait_to_finish() # let a running update finish before the editor closes
		_thread = null


## Not during command-line runs (exports, imports, scripts): an export must use
## exactly the files you tested, never freshly downloaded ones.
func _should_run_on_open() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	for arg in OS.get_cmdline_args():
		if arg.begins_with("--export") or arg in ["--import", "--script", "-s", "--doctool"]:
			return false
	return true


func _start() -> void:
	if OS.get_name() == "Android":
		# The Android editor can't run git (it's in its own sandbox).
		print_rich("[color=yellow]Submodule Updater:[/color] on Android, update addons from Termux in the project folder: [code]git pull && git submodule update --init --remote --merge[/code]")
		return
	if _thread:
		if _thread.is_alive():
			print("Submodule Updater: an update is already running.")
			return
		_thread.wait_to_finish()
	OS.set_environment("GIT_TERMINAL_PROMPT", "0") # never wait for a password prompt
	print("Submodule Updater: checking addons...")
	_thread = Thread.new()
	_thread.start(_work.bind(ProjectSettings.globalize_path("res://")))


func _work(project_dir: String) -> void:
	var report: Dictionary = _Core.new().run(project_dir)
	_finish.call_deferred(report)


func _finish(report: Dictionary) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	if not report.ok:
		push_warning("Submodule Updater: " + report.message)
		return
	if report.results.is_empty():
		print("Submodule Updater: " + (report.message if not report.message.is_empty() else "nothing to update."))
		return

	var changed := false
	var lines := PackedStringArray()
	for r: Dictionary in report.results:
		match r.status:
			"updated":
				changed = true
				lines.append("  [color=green]updated[/color]  %s  %s" % [r.path, r.detail])
			"downloaded":
				changed = true
				lines.append("  [color=green]downloaded[/color]  %s  %s" % [r.path, r.detail])
			"up_to_date":
				lines.append("  up to date  %s" % r.path)
			"skipped":
				lines.append("  [color=yellow]skipped[/color]  %s: %s" % [r.path, r.detail])
				push_warning("Submodule Updater: skipped %s: %s" % [r.path, r.detail])
			_:
				lines.append("  [color=red]couldn't update[/color]  %s: %s" % [r.path, r.detail])
				push_warning("Submodule Updater: couldn't update %s (offline?): %s" % [r.path, r.detail])
	print_rich("Submodule Updater:\n" + "\n".join(lines))
	if changed:
		print_rich("  [color=gray]To keep these versions in your game's repo: git add addons && git commit -m \"Update addons\"[/color]")
		EditorInterface.get_resource_filesystem().scan() # load the new files
