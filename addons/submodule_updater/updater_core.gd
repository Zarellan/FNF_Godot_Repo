extends RefCounted
## The git work of Submodule Updater, kept apart from the editor plugin so it
## can run on a background thread (and be tested on its own).
##
## For every submodule of the project it runs
## [code]git submodule update --init --remote --merge[/code], with safety checks:
## - a submodule with uncommitted changes is skipped (your edits are never touched),
## - a submodule with commits that aren't pushed yet is skipped,
## - only fast-forward updates are allowed, so git never creates merge commits,
## - git never asks for a password (it would hang), and a stalled download gives up,
## - nothing is ever deleted, and on any error the files stay as they were.

## Added to every git call (see the list above).
const _GIT_SAFETY: PackedStringArray = [
	"-c", "merge.ff=only",
	"-c", "http.lowSpeedLimit=1000",
	"-c", "http.lowSpeedTime=20",
	"-c", "credential.interactive=never",
	"-c", "core.askPass=",
]


## Runs the update for the project in [param project_dir] (an absolute path).
## Returns {ok: bool, message: String, results: Array of Dictionary}; each result
## has path, status ("updated", "downloaded", "up_to_date", "skipped" or
## "failed") and detail.
func run(project_dir: String) -> Dictionary:
	var report := {ok = false, message = "", results = []}
	var version := _git(project_dir, ["--version"])
	if version.code != 0 or not version.out.begins_with("git version"):
		report.message = "Git wasn't found. Install Git (and make sure the 'git' command works in a terminal) to update addons."
		return report

	var top := _git(project_dir, ["rev-parse", "--show-toplevel"])
	if top.code != 0:
		report.message = "This project isn't a git repository, so there are no submodules to update."
		return report
	var root: String = top.out.strip_edges()
	# Where the project sits inside the repo ("" when it's the repo's root folder).
	# Only submodules inside the project are touched, never those of a bigger
	# repository the project happens to be in.
	var prefix: String = _git(project_dir, ["rev-parse", "--show-prefix"]).out.strip_edges()
	if not FileAccess.file_exists(root.path_join(".gitmodules")):
		report.ok = true
		report.message = "This project has no submodules."
		return report

	var listing := _git(root, ["config", "--file", ".gitmodules", "--get-regexp", "^submodule\\..*\\.path$"])
	if listing.code != 0:
		report.message = "Couldn't read .gitmodules:\n" + listing.out
		return report

	for line: String in String(listing.out).split("\n", false):
		var parts: PackedStringArray = line.strip_edges().split(" ", false, 1)
		if parts.size() == 2 and parts[1].begins_with(prefix):
			var name: String = parts[0].trim_prefix("submodule.").trim_suffix(".path")
			report.results.append(_update_one(root, name, parts[1]))
	if report.results.is_empty():
		report.message = "This project has no submodules."
	report.ok = true
	return report


func _update_one(root: String, name: String, path: String) -> Dictionary:
	var result := {path = path, status = "failed", detail = ""}
	var status := _git(root, ["submodule", "status", "--", path])
	if status.code != 0:
		result.detail = _last_line(status.out)
		return result
	var folder := root.path_join(path)

	if status.out.strip_edges().begins_with("-"):
		# Not downloaded yet (a fresh clone): download it.
		var init := _git(root, ["submodule", "update", "--init", "--remote", "--merge", "--", path])
		if init.code != 0:
			result.detail = _last_line(init.out)
			return result
		_stay_on_branch(root, name, folder)
		result.status = "downloaded"
		result.detail = _describe(folder)
		return result

	# Never touch work in progress.
	var changes := _git(folder, ["status", "--porcelain", "--untracked-files=no"])
	if changes.code != 0:
		result.detail = _last_line(changes.out)
		return result
	if not changes.out.strip_edges().is_empty():
		result.status = "skipped"
		result.detail = "it has changes that aren't committed. Commit and push them (or undo them) and it will update next time."
		return result
	var unpushed := _git(folder, ["rev-list", "--count", "HEAD", "--branches", "--not", "--remotes"])
	if unpushed.code == 0 and unpushed.out.strip_edges().to_int() > 0:
		result.status = "skipped"
		result.detail = "it has %d commit(s) that aren't pushed yet. Push them and it will update next time." % unpushed.out.strip_edges().to_int()
		return result

	var before: String = _git(folder, ["rev-parse", "HEAD"]).out.strip_edges()
	var update := _git(root, ["submodule", "update", "--remote", "--merge", "--", path])
	if update.code != 0:
		result.detail = _last_line(update.out)
		return result
	_stay_on_branch(root, name, folder)
	var after: String = _git(folder, ["rev-parse", "HEAD"]).out.strip_edges()
	if after == before:
		result.status = "up_to_date"
	else:
		result.status = "updated"
		result.detail = "%s -> %s" % [before.left(7), _describe(folder)]
	return result


## A freshly downloaded submodule sits on no branch ("detached HEAD"), where
## commits are easy to lose. Put it on its branch (main) when that's safe: the
## branch has nothing unpushed and the remote branch is exactly what's checked out.
func _stay_on_branch(root: String, name: String, folder: String) -> void:
	if _git(folder, ["rev-parse", "--abbrev-ref", "HEAD"]).out.strip_edges() != "HEAD":
		return # already on a branch
	var branch: String = _git(root, ["config", "--file", ".gitmodules", "submodule.%s.branch" % name]).out.strip_edges()
	if branch.is_empty() or branch == ".":
		var remote_head := _git(folder, ["symbolic-ref", "--short", "refs/remotes/origin/HEAD"])
		if remote_head.code != 0:
			return
		branch = remote_head.out.strip_edges().trim_prefix("origin/")
	var remote_commit := _git(folder, ["rev-parse", "origin/" + branch])
	if remote_commit.code != 0 or remote_commit.out.strip_edges() != _git(folder, ["rev-parse", "HEAD"]).out.strip_edges():
		return
	var local_branch := _git(folder, ["rev-parse", "--verify", "--quiet", branch])
	if local_branch.code == 0:
		var unpushed := _git(folder, ["rev-list", "--count", branch, "--not", "--remotes"])
		if unpushed.code != 0 or unpushed.out.strip_edges().to_int() > 0:
			return # never move a branch with unpushed work
	_git(folder, ["checkout", "-q", "-B", branch, "--track", "origin/" + branch])


## Short commit id and message of what's checked out.
func _describe(folder: String) -> String:
	return _git(folder, ["log", "-1", "--format=%h \"%s\""]).out.strip_edges()


func _git(cwd: String, args: PackedStringArray) -> Dictionary:
	var full := PackedStringArray(["-C", cwd])
	full.append_array(_GIT_SAFETY)
	full.append_array(args)
	var output := []
	var code := OS.execute("git", full, output, true)
	return {code = code, out = "".join(PackedStringArray(output))}


func _last_line(text: String) -> String:
	var lines := text.strip_edges().split("\n", false)
	return lines[lines.size() - 1].strip_edges() if lines.size() > 0 else "unknown error"
