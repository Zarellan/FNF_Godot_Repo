# Submodule Updater

When the project opens in the Godot editor, it updates the project's git
submodules (your addons) to their latest version, in the background.
It also runs any time from **Project > Tools > Update addons (git submodules)**.

## Install

1. Copy the `submodule_updater` folder into the project's `addons/` folder.
2. Enable it in **Project > Project Settings > Plugins**.

It needs Git installed (the `git` command must work in a terminal).

## What it does

For every submodule inside the project it runs:

```
git submodule update --init --remote --merge
```

- **Updates** each addon to the newest version on GitHub.
- **Downloads** addons whose folders are still empty (a project cloned without
  `--recurse-submodules`).
- Keeps each addon on its branch (`main`), so you can edit it and push from its
  folder right away.
- Reports what happened in the Output panel. After an update, Godot reloads the
  new files.

## Safety

- **Your work is never touched.** An addon with uncommitted changes, or with
  commits that aren't pushed yet, is skipped (with a warning saying why). Push or
  undo them and it updates next time.
- **Only fast-forward updates.** Git never creates merge commits in your addons.
- **Offline or GitHub unreachable:** it reports it and keeps the current files.
- **Never waits for a password**, and gives up on a stalled download.
- **Never deletes anything.**
- **Only this project's submodules,** even if the project sits inside a bigger
  repository.
- **Doesn't run during command-line exports or imports** (`--headless`,
  `--export-release`...), so an export always uses the files you tested.
- **Doesn't commit anything** in your game. To keep the new addon versions in the
  game's repo:

  ```
  git add addons
  git commit -m "Update addons"
  ```

## Android

The Android editor can't run Git (it's in its own sandbox), so on Android the
plugin only prints a reminder. Update from Termux, in the project folder:

```
git pull && git submodule update --init --remote --merge
```

## Turning it off

For a finished game, disable it in **Project > Project Settings > Plugins**. The
addons then stay on the version you built with.

It's only for the editor and does nothing in the exported game. To leave it out
of the `.pck`, add `addons/submodule_updater/*` to the export preset's
**Resources > Filters to exclude files**.
