<img alt="CPUtil icon" src="https://raw.githubusercontent.com/So-Cool/CPUtil/refs/heads/master/CPUtil/Assets.xcassets/AppIcon.appiconset/icon_512x512.png" width="124px" />

# CPUtil

CPUtil shows how busy / hot your Mac is with an animated skin:
a picture that changes as the load / temperature goes up.
It can show the skin in a floating window, in the menu bar and in the Dock,
for all the processors together, for each processor or
for the efficiency and performance cores separately.

Its settings live in a human-readable JSON file and its skins are
plain folders (bundles) of images, so both can be kept in dotfiles.

Skin examples are available in [So-Cool/CPUtil-skins][skins];
the default is a nixie tube:

| All-in-one | Efficiency Cores | Performance Cores |
| :---: | :---: | :---: |
| ![Nixie CPU](https://raw.githubusercontent.com/So-Cool/CPUtil-skins/refs/heads/master/gifs/nixie.gif) | ![Nixie E](https://raw.githubusercontent.com/So-Cool/CPUtil-skins/refs/heads/master/gifs/nixie-e.gif) | ![Nixie P](https://raw.githubusercontent.com/So-Cool/CPUtil-skins/refs/heads/master/gifs/nixie-p.gif) |

> - [Installation](#installation)
> - [Indicators](#indicators)
> - [Settings](#settings)
> - [The config file](#the-config-file)
> - [Skins](#skins)
> - [Temperature mode](#temperature-mode)
> - [Multiple screens](#multiple-screens)
> - [URL actions](#url-actions)
> - [Energy use](#energy-use)
> - [Files and uninstalling](#files-and-uninstalling)
> - [Development](#development)
> - [Releasing](#releasing)
> - [History](#history)

## Installation

CPUtil requires MacOS 14 (Sonoma) or later, on Apple Silicon or Intel.

> [!IMPORTANT]
> **First launch**
>
> Upon first launch, CPUtil shows a short introduction,
> writes its default settings to `~/.config/cputil/config.json`,
> creates the `~/.config/cputil/skins` folder and
> shows the default skin in a window at the top right of the main screen.
>
> To open the settings:
>
> - click the Dock icon if shown;
> - navigate to **CPUtil › Settings…** (<kbd>⌘,</kbd>) when the app is in
>   focus;
> - click on the indicator window when the Dock icon is hidden and no
>   click-through is enabled;
> - click **Settings…** in the menu of a menu bar indicator if shown; or
> - opening CPUtil again from the Finder, Launchpad or Spotlight
>   while it runs.

> [!WARNING]
> **App signing and quarantine**
>
> The app is signed ad hoc but not notarised by Apple, so the first time
> you open it MacOS says it cannot check it for malicious software.
> Either:
>
> - open it once, then go to **System Settings › Privacy & Security**,
>   scroll down and click **Open Anyway** next to the message about CPUtil; or
> - remove the quarantine attribute in Terminal:
>
>   ```sh
>   xattr -dr com.apple.quarantine "/Applications/CPUtil.app"
>   ```
>
> Homebrew removes the quarantine attribute after installing the app,
> so MacOS opens it without the warning.

### Manual

Download `CPUtil-<version>.zip` from the [latest release][release],
unzip it and move **CPUtil.app** to `/Applications`.

### Homebrew

```sh
brew install --cask so-cool/tap/cputil
```

## Indicators

Each indicator can be turned on and off independently.

**Window.**
A borderless window showing the skin, which you can drag anywhere.
It can float above all windows, behave like a normal window or sit on
the desktop behind all windows.
Only the visible pixels of the skin catch the pointer:
clicks on its transparent parts go through to the windows below and
"fade on hover" only reacts over the skin itself.
The window can show one skin for the whole CPU or a grid with one skin per
processor (the efficiency cores and the performance cores on separate rows) or
one per kind of core.
It can hide itself while another app is in full screen, for instance when
watching a full-screen video or presenting slides.

**Menu bar.**
The skin, the percentage or both.
The percentage uses fixed-width digits padded to three digits, so the item does
not move when the load goes from 5% to 42% to 100%.
It can show a single item, one item per processor or one item for the
efficiency cores (**E**) and one for the performance cores (**P**).
<kbd>⌘-drag</kbd> an item to move it;
its position is remembered.
Click it for a menu with the settings and **Quit**.

**Dock.**
The Dock icon can be hidden.
When shown, it can show the skin instead of the app icon, with the percentage
(or temperature) in a pill at the bottom.
Hiding or showing the Dock icon applies immediately.

## Settings

The settings window has six panes.
Everything in them is saved to the [config file](#the-config-file),
except **Launch at Login**, which is a system state
(**System Settings › General › Login Items**).

| Pane     | What it controls |
| -------- | ---------------- |
| General  | Shows where the config file is, with buttons to open it or show it in the Finder, and reports errors in it. Launch at login. A **Quit CPUtil** button (<kbd>⌘Q</kbd>) since the app keeps running when the Dock icon and the menu bar items are hidden. |
| Load     | CPU usage or CPU temperature, the temperature range, how often to sample, averaging, the minimum time each image is shown and sampling less often on battery. |
| Window   | The indicator window: level, size, opacity, locking, ignoring clicks, fading on hover, hiding in full screen or over windows filling the screen, what it shows (all processors, each processor or the two kinds of cores), the number of grid columns, the shadow, which screens it is on and buttons to move it to a corner of its screen. |
| Menu Bar | The menu bar indicator: skin, percentage or both with one item, one per processor or one per kind of core. |
| Dock     | Whether the Dock icon is shown, whether it shows the skin and whether it shows the percentage. |
| Skins    | The installed skins with live previews and buttons to import, export, move to the Trash, use and open the skins folder. Also the **Image Changes** setting. |

### Stopping the image from flickering

When the load hovers around the boundary between two images, the skin can
switch back and forth all the time.
Three settings in the **Load** pane help:

- **Average Over** shows the average load over the last few seconds, which
  smooths out short spikes.
  This is usually the most effective.
- **Show Each Image for at Least** keeps an image on screen for a minimum time
  before the next one can replace it.
  With **Blend Continuously**, the skin still follows the load freely
  between the same two images.
- **Sample Every** reads the load less often, which also uses less energy.

### Image changes

Skins have a small number of images, from the lowest load to the highest.
**Image Changes** decides what happens between them:

| Value               | Config file     | Effect |
| ------------------- | --------------- | ------ |
| As the Skin Prefers | `"skin"`        | What the skin asks for in its manifest (by default, cross-fade). |
| Blend Continuously  | `"allow"`       | Two neighbouring images are blended continuously, so the skin follows the load exactly. |
| Cross-Fade          | `"transitions"` | Only the images themselves are shown, but changing from one to the next cross-fades over half a second. |
| Switch Instantly    | `"disallow"`    | Only the images themselves are shown and they change abruptly. |

The previews in the **Skins** pane go up and down through the images
(1.5 seconds per image) and show the effect of the current setting.

## The config file

The settings are saved in:

```
~/.config/cputil/config.json
```

or in `$XDG_CONFIG_HOME/cputil/config.json` if `XDG_CONFIG_HOME` is set in
the app's environment (usually missing for apps opened from the Finder).

- The file is rewritten, with sorted keys, whenever a setting is changed in the
  app.
- Changes made to the file by anything else are applied immediately.
- It is read as JSON5, so comments and trailing commas are allowed, but they
  are lost the next time the app rewrites the file.
- Missing keys take their default value and so do invalid values (a misspelt
  option, a string instead of a number).
  Out-of-range numbers are clamped.
- If the file is not valid JSON, the app keeps its current settings, shows the
  error in the **General** pane and does not overwrite the file until it is
  fixed.

### Keeping the config in a dotfiles repository

Symlinks are followed and kept:
the app writes to the target of a symlinked file, and watches the folder the
target is in.
Either symlink the whole folder:

```sh
ln -s ~/dotfiles/cputil ~/.config/cputil
```

or only the file, or only the skins folder:

```sh
ln -s ~/dotfiles/cputil/config.json ~/.config/cputil/config.json
ln -s ~/dotfiles/themes/cputil ~/.config/cputil/skins
```

Settings that only make sense on one Mac are not in this file but in the app's
preferences (see [Files](#files-and-uninstalling)):
the position of the window on each screen, the position of the menu bar items,
the last settings pane and whether the app was launched before.

### Reference (default) config

```json
{
  "dock" : {
    "showsIcon" : true,
    "showsLoad" : false,
    "showsText" : true
  },
  "menuBar" : {
    "content" : "percentage",
    "enabled" : false,
    "items" : "global"
  },
  "monitor" : {
    "averaging" : 0,
    "hold" : 0,
    "interval" : 2,
    "slowerOnBattery" : true,
    "source" : "usage",
    "temperatureMax" : 100,
    "temperatureMin" : 40
  },
  "skin" : {
    "mixedImages" : "skin",
    "name" : "Default"
  },
  "window" : {
    "columns" : 0,
    "enabled" : true,
    "fadesOnHover" : false,
    "hidesInFullScreen" : false,
    "hidesOverFilledWindows" : false,
    "ignoresClicks" : false,
    "level" : "aboveAll",
    "locked" : false,
    "opacity" : 1,
    "scale" : 1,
    "screens" : "main",
    "shadow" : true,
    "split" : "global"
  }
}
```

#### `monitor`: what is measured and how

| Key               | Values                          | Default   | Meaning |
| ----------------- | ------------------------------- | --------- | ------- |
| `source`          | `"usage"`, `"temperature"`      | `"usage"` | Show the CPU usage or the temperature of the hottest CPU core (see [Temperature mode](#temperature-mode)). |
| `interval`        | 0.5 -- 60                       | `2`       | Seconds between two samples. |
| `averaging`       | 0 -- 600                        | `0`       | Show the average over this many seconds; `0` turns averaging off. |
| `hold`            | 0 -- 600                        | `0`       | Minimum number of seconds a skin image stays on screen; `0` turns it off. |
| `slowerOnBattery` | `true`, `false`                 | `true`    | Sample half as often on battery and in Low Power Mode. |
| `temperatureMin`  | 0 -- 149                        | `40`      | Temperature (°C) shown by the first image of the skin. |
| `temperatureMax`  | above `temperatureMin`, max 150 | `100`     | Temperature (°C) shown by the last image of the skin. |

#### `skin`: the skin used by every indicator

| Key           | Values                                             | Default     | Meaning |
| ------------- | -------------------------------------------------- | ----------- | ------- |
| `name`        | a skin bundle name                                 | `"Default"` | The skin bundle name in the skins folder without the `.cputil` extension. `"Default"` is the skin built into the app (Nixie, a nixie tube with its own images for each kind of core, sharp on Retina screens), unless a skin bundle has that name. If there is no such skin, the default skin is used. |
| `mixedImages` | `"skin"`, `"allow"`, `"transitions"`, `"disallow"` | `"skin"`    | See [Image changes](#image-changes). |

#### `window`: the indicator window

| Key                      | Values                                  | Default      | Meaning |
| ------------------------ | --------------------------------------- | ------------ | ------- |
| `enabled`                | `true`, `false`                         | `true`       | Show the window. |
| `screens`                | `"main"`, `"all"`, `"pointer"`          | `"main"`     | Show it on the main screen (the one with the menu bar), on every screen or on the screen with the pointer. See [Multiple screens](#multiple-screens). |
| `split`                  | `"global"`, `"perCPU"`, `"clusters"`    | `"global"`   | One skin for all processors, one per processor or one for the efficiency cores and one for the performance cores. On Intel Macs, `"clusters"` shows a single skin. |
| `columns`                | 0 -- 64                                 | `0`          | Number of columns of the grid when split. `0` is automatic: one row per kind of core, unless there are more than 8 cores of a kind. |
| `level`                  | `"normal"`, `"aboveAll"`, `"behindAll"` | `"aboveAll"` | A normal window, above all other windows or on the desktop behind all windows. |
| `scale`                  | 0.05 -- 1                               | `1`          | Size of the skin relative to its own size. The **Size** slider moves in steps of 0.05; positions are remembered per step. Each skin gets back the size it had when last used, when chosen in the settings or with a URL (not when `skin.name` is edited here). |
| `opacity`                | 0.1 -- 1                                | `1`          | Opacity of the window. |
| `shadow`                 | `true`, `false`                         | `true`       | Draw a shadow around the visible pixels of the skin. |
| `locked`                 | `true`, `false`                         | `false`      | The window cannot be dragged. |
| `ignoresClicks`          | `true`, `false`                         | `false`      | All clicks go through to the windows below. Only a locked window can ignore clicks. |
| `fadesOnHover`           | `true`, `false`                         | `false`      | Fade the window to 20% of its opacity while the pointer is over the skin to see what is behind it. |
| `hidesInFullScreen`      | `true`, `false`                         | `false`      | Hide the indicator window while another app is in full-screen mode: Split View or a full-screen app, video, presentation or game. The window then appears on a desktop when you switch to it instead of sliding in with it. When the menu bar hides itself, an ordinary window filling the screen cannot be told apart from a full screen one so only real full screen (and Split View) counts, unless `hidesOverFilledWindows` is on. |
| `hidesOverFilledWindows` | `true`, `false`                         | `false`      | With `hidesInFullScreen`, also hide the window while a window of another app fills the screen (maximised edge to edge, between the menu bar and the Dock). Windows are then checked every 2 seconds, since nothing tells when an app maximises a window. |

A window behind all other windows (`"behindAll"`) is always locked and ignores clicks.

#### `menuBar`: the menu bar indicator

| Key       | Values                               | Default        | Meaning |
| --------- | ------------------------------------ | -------------- | ------- |
| `enabled` | `true`, `false`                      | `false`        | Show the indicator in the menu bar. |
| `content` | `"skin"`, `"percentage"`, `"both"`   | `"percentage"` | What each item shows. |
| `items`   | `"global"`, `"perCPU"`, `"clusters"` | `"global"`     | One item, one per processor or one per kind of core. |

#### `dock`: the Dock icon

| Key         | Values          | Default | Meaning |
| ----------- | --------------- | ------- | ------- |
| `showsIcon` | `true`, `false` | `true`  | Show the app in the Dock (and in the <kbd>⌘-Tab</kbd> switcher). |
| `showsLoad` | `true`, `false` | `false` | Show the skin in the Dock icon instead of the app icon. |
| `showsText` | `true`, `false` | `true`  | Also show the percentage (or the temperature) in the Dock icon. |

## Skins

A skin is a bundle (folder) containing a `manifest.json` file and
the images of the skin, from the lowest to the highest load:

```
Flame.cputil/
├── manifest.json
├── 0.png
├── 1.png
└── 2.png
```

```json
{
  "name": "Flame",
  "author": "Author",
  "mixedImages": "transitions",
  "frames": ["0.png", "1.png", "2.png"]
}
```

| Key                 | Required | Meaning |
| ------------------- | -------- | ------- |
| `name`              | yes      | The name shown in the settings. |
| `frames`            | yes      | The image files, relative to the skin folder (bundle), from the lowest load to the highest. Any format MacOS can read: PNG, TIFF, JPEG, HEIC, etc. Use transparency for anything that is not part of the picture. |
| `framesEfficiency`  | no       | The images for the efficiency cores, used instead of `frames` when the window or the menu bar shows the kinds of cores separately (`"clusters"`) or each processor separately (`"perCPU"`). Can have a different number of images than `frames`. |
| `framesPerformance` | no       | The same for the performance cores. |
| `author`            | no       | Shown under the name in the settings. |
| `mixedImages`       | no       | How the skin prefers to be shown when the user setting is "As the Skin Prefers": `"allow"`, `"transitions"` (the default) or `"disallow"`. See [Image changes](#image-changes). |
| `size`              | no       | The size of the skin in points, as `{"width": 120, "height": 80}`. By default, the size of the largest image in pixels. For sharp images on Retina screens, make the images twice the size and set `size` to half their size. |
| `formatVersion`     | no       | `1`. Skins with a higher version are refused so a future format can change. |

The load range is divided evenly between the images:
with 5 images, the first is shown from 0% to 25%, the second from 25% to 50%,
etc., with the last one only at 100%.
All the images, including those of `framesEfficiency` and `framesPerformance`,
are assumed to have the same pixel density;
smaller images are centred.
The Dock -- as well as the window and the menu bar when they show a single
skin -- always use `frames`;
so does a Mac without efficiency cores.
The manifest can contain comments and trailing commas.

### Installing, exporting and removing skins

Skins are in `~/.config/cputil/skins`.
Each folder (bundle) in it is a skin, whether or not its name ends in
`.cputil`.
Symlinked skin bundles are followed.
The folder is watched:
add, change or remove a skin there and the app picks it up immediately.
Bundles that are not valid skins are listed at the bottom of the **Skins**
pane, with the reason.

With the `.cputil` extension, the Finder shows a skin folder as a single file
(bundle), like an app:
double-click to install and right-click and choose **Show Package Contents**
to look inside.
In the **Skins** pane:

- **+** (or dragging skins onto the list or double-clicking a `.cputil` file
  in the Finder) copies skins into the skins folder.
  A skin with the same bundle name as an installed one gets a number added.
- **Export…** writes the selected skin as a `.cputil` bundle, to share it.
  The default skin is exported as PNG images so it can be used as
  a starting point for your own skin.
- **−** moves the bundle of the selected skin to the Trash.
  The default skin is part of the app and cannot be removed.
- The folder button opens the skins folder in the Finder.
- Double-click a skin or select it and click **Use Selected Skin** to use it.

## Temperature mode

In the **Load** pane, choose **CPU Temperature** to make the skin follow the
temperature of the hottest CPU core instead of the usage.
The range between **First Image At** and **Last Image At**
(40 °C to 100 °C by default) is divided between the images of the skin,
as for the usage.
An Apple silicon Mac idles around 30--45 °C, which is why the range does not
start at 0 by default.
The current reading is shown in the pane.

In this mode, the temperature (for example `56°`) replaces the percentage in
the menu bar and the Dock.
Indicators set to show each processor or each kind of core show a single
temperature since the cores do not have their own sensors.

MacOS has no public interface for the CPU temperature.
CPUtil reads the die sensors of Apple Silicon chips (`PMU tdie…`) with the
private `IOHIDEventSystemClient` functions of IOKit as other system monitors
do.
This may stop working after a MacOS update, in which case the temperature
shows as `–°`.
It does not work on Intel Macs.
Each reading waits a few milliseconds for the sensors, off the main thread.

## Multiple screens

**Show On** (`window.screens`) decides where the window indicator appears:

- **Main Screen** uses the screen with the menu bar;
- **Every Screen** places one window on each screen; and
- **Screen with the Pointer** creates only one window that jumps to whichever
  screen the pointer moves to.

Each screen remembers the position of its window for each skin and size, so
plugging a display back in, moving the pointer back to a screen or going back
to a skin or a size puts the window where you left it on that screen.
A new skin or size keeps the window where it is;
a screen without a remembered position gets the window in its top right
corner.
A window stays on its screen:
dragging it past the edge brings it back.
In the **Window** pane, the **Move** buttons move the windows by one point
(ten with <kbd>⌥</kbd>, and on and on while a button is held) and the
**Move To** buttons move them to a corner of their screens, clear of the menu
bar and the Dock.

## URL actions

CPUtil handles `cputil://` URLs so it can be controlled from terminal,
a keyboard shortcut tool or a script:

```sh
open -g "cputil://execute-action?name=toggle-window"
open -g "cputil://execute-action?name=set-opacity&value=+0.1"
open "cputil://execute-action?name=open-settings&pane=skins"
open -g "cputil://execute-action?name=select-skin&skin=nixie&corner=bottom-right"
```

| Action                       | Effect |
| ---------------------------- | ------ |
| `toggle-window`              | Show the indicator window if it is hidden, hide it otherwise. |
| `show-window`                | Show the indicator window. |
| `hide-window`                | Hide the indicator window. |
| `toggle-full-screen-hiding`  | Turn **Hide When an App Is in Full Screen** on or off. |
| `enable-full-screen-hiding`  | Turn it on. |
| `disable-full-screen-hiding` | Turn it off. |
| `toggle-fill-screen-hiding`  | Turn **Also When a Window Fills the Screen** on or off. Turning it on also turns on **Hide When an App Is in Full Screen**, without which it has no effect. |
| `enable-fill-screen-hiding`  | Turn it on (and the hiding in full screen). |
| `disable-fill-screen-hiding` | Turn it off (the hiding in full screen is left as it is). |
| `set-opacity&value=0.6`      | Set the opacity of the window, from 0.1 to 1. |
| `set-opacity&value=+0.1`     | Raise (`+`) or lower (`-`) the opacity by a step. |
| `move-window&corner=top-left` | Move the window to a corner of its screen: `top-left`, `top-right`, `bottom-left` or `bottom-right`. |
| `move-window&x=100&y=40`     | Put the top left corner of the window at this position, in points from the top left corner of its screen. Either coordinate can be left out. |
| `move-window&x=+10&y=-5`     | Move the window by this many points (`+` right or down, `-` left or up); absolute and relative coordinates can be mixed. |
| `select-skin&skin=nixie`     | Use a skin: the name of its folder without `.cputil` (as `skin.name` in the config file); case does not matter if there is no exact match. The window gets back the size and the place it had with that skin. |
| `select-skin&skin=nixie&corner=…` | Use a skin then move the window, with the parameters of `move-window` (`corner`, or `x` and `y`). |
| `open-settings&pane=skins`   | Open the settings at a pane: `general`, `load`, `window`, `menu-bar`, `dock` or `skins`. Without `pane`, at the pane shown last. |
| `launch`                     | Nothing more: opening any of these URLs launches CPUtil if it is not running. |
| `quit`                       | Quit CPUtil. |

The actions change the settings (`window.enabled`, `window.hidesInFullScreen`,
`window.hidesOverFilledWindows`, `window.opacity` and `skin.name` in the
config file) as the settings window would so the choices are kept when
CPUtil is relaunched; moves are remembered as if the window were dragged.
With several windows (**Every Screen**), each window moves on its own screen.
The app you were using keeps the focus (`-g` also avoids the brief switch),
except with `open-settings`, which brings the settings window to the front.
Unknown actions and values are ignored.

## Energy use

CPUtil tries to cost as little as possible:

- the load is only sampled while at least one indicator is shown and not while
  the displays are asleep, the screen is locked or another user is logged in
  on the screen;
- by default it samples every 2 seconds and half as often on battery and in
  Low Power Mode;
- skins are rendered once per size and screen scale and blended images are
  cached;
- indicators are only redrawn when what they show changes and windows that
  cannot be seen (covered by other windows or on another space) are not
  redrawn;
- the pointer is only followed when needed:
  for clicks through the transparent parts of the skin, fading on hover or
  **Screen with the Pointer**;
- Dock icon animations run at 15 frames per second since each redraw of
  the Dock icon also costs CPU in the Dock itself; and
- the window shadow and cross-fades can be turned off (**Window Shadow** in the
  **Window** pane, **Switch Instantly** for **Image Changes**).

To use even less, sample less often, show the skin in only one place and
prefer the percentage in the menu bar over the skin.

## Files and uninstalling

| Path                                          | Contents |
| --------------------------------------------- | -------- |
| `~/.config/cputil/config.json`               | The settings. |
| `~/.config/cputil/skins/`                    | The installed skins. |
| `~/Library/Preferences/me.kcpr.cputil.plist` | Settings that only make sense on this Mac: the window position on each screen (`WindowPosition.<display UUID>`), the menu bar item positions, the last settings pane (`LatestSettingsPane`) and whether the app was launched before (`HasLaunched`). |

To uninstall, quit CPUtil, turn off **Launch at Login** (or remove it from
**System Settings › General › Login Items**) and move the app to the Trash.
To also remove its data:

```sh
defaults delete me.kcpr.cputil
rm -r ~/.config/cputil  # careful if it is a symlink to your dotfiles
```

With Homebrew, `brew uninstall --zap cputil` removes the app and its
preferences but leaves `~/.config/cputil` alone.

## Development

CPUtil builds with Xcode 16.4 or later in the Swift 6 language mode.

- `CPUtil/` is the app.
  The indicators (window, menu bar and Dock) are AppKit;
  the settings are SwiftUI views in an AppKit window.
  `Model/` holds the settings (`Config` and `Settings`), the skin library,
  the load monitor, the temperature sensor and the power state.
- `Packages/CPUtilKit/` is the logic that does not depend on the app,
  with its tests:
  CPU load sampling, averaging and frame holding, skin loading and writing
  (`SkinBundle` and `SkinManifest`) and skin rendering.

Run the tests from Xcode (<kbd>⌘U</kbd>) or with:

```sh
swift test --package-path Packages/CPUtilKit
```

To run a development build without touching your real settings,
point it at another config folder and preferences domain;
for example:

```sh
xcodebuild \
  -project "CPUtil.xcodeproj" \
  -scheme "CPUtil" \
  -derivedDataPath build \
  PRODUCT_BUNDLE_IDENTIFIER=me.kcpr.cputil.dev build
XDG_CONFIG_HOME=/tmp/cputil-dev \
  "build/Build/Products/Debug/CPUtil.app/Contents/MacOS/CPUtil"
```

Every push and pull request is built and tested by the CI workflow
(`.github/workflows/ci.yml`).

## Releasing

1. Set the version and the build number of the **CPUtil** target
   (`MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`;
   **Version** and **Build** in the target's General tab).
   The build number goes up by one with each release.
2. Merge into `master`, then push a tag named after the version from there:

   ```sh
   git tag v1.0
   git push origin v1.0
   ```

The release workflow (`.github/workflows/release.yml`) then:

1. checks that the tag matches the version of the project and that the build
   number is greater than that of the latest release;
2. runs the tests;
3. builds a universal (Apple silicon and Intel) app, ad-hoc signed, with
   the version and the build number of the project;
4. publishes a GitHub release with `CPUtil-<version>.zip` and
   generated release notes; and
5. updates the version and checksum of the homebrew cask in [So-Cool/tap][tap]
   and pushes it if the `TAP_GITHUB_TOKEN` repository secret is set
   (a fine-grained personal access token with **Contents: Read and write**
   permission on the tap repo)
   and skips this step otherwise.

A failed check stops the workflow before anything is published:
fix the project, then move the tag
(`git tag -f v1.0` and `git push -f origin v1.0`).

## License

CPUtil is released under the [MIT License](LICENSE).

[skins]: https://github.com/So-Cool/CPUtil-skins
[release]: https://github.com/So-Cool/cputil/releases/latest
[tap]: https://github.com/So-Cool/homebrew-tap
