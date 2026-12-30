# This fork

This branch is an upstream release plus a palette that shows and hides like macOS Spotlight. Where this
page and another one disagree, this page is right: the others keep upstream's text so that they merge
cleanly.

## The motion

- **Springs.** `Palette/SpotlightPalettePanel.swift` subclasses `PalettePanel` and replaces AppKit's
  `.documentWindow` animation with Spotlight's springs. Show animations and Reduce Motion turn it off.
  The fade keeps its own time with a display link, because AppKit's window animator skipped it on some
  closes.
- **Hiding.** The panel is ordered out for real, so the keyboard moves on at once, then ordered back in
  for its fade as a window that cannot become key. "Visible" therefore means `isPresented`. A leaving
  panel stops laying out its content and holds new frames back, so upstream's hide code can reset
  the palette at once without the reset showing.
- **Margin.** The surface sits in a transparent 72-point margin that holds the stretch. Use
  `surfaceFrame` for what the user sees and `frame` for the window. SwiftUI's `.global` space
  starts at the window's corner.
- **Shadow.** The panel is `.titled`, because AppKit gives only titled windows the shadow Spotlight has.
  Its hidden title bar lies in the margin.

## Building and installing it

```sh
./Scripts/build-fork.sh             # -> build/DerivedData/Build/Products/Release/Tinycast.app
./Scripts/build-fork.sh --install   # also replaces /Applications/Tinycast.app
```

It needs the [self-signed identity](signing.md#1-create-the-tinycast-self-signed-identity-once). The
bundle ID `dev.hareki.tinycast` keeps settings, history, Keychain items and privacy grants apart from
the official app. It also turns the updater off, since `ReleaseChannel` knows only upstream's IDs.

Both apps install to the same path, so remove the official one first. If it came from Homebrew, run
`brew uninstall tinycast` before installing the fork: afterwards, that command deletes the fork.

## Moving to a new upstream release

Each upstream release gets its own branch here, named after it, such as `0.23.0`.

```sh
git fetch --force https://github.com/abue-ammar/tinycast.git tag vOLD tag vNEW
git switch -c NEW OLD
git rebase --onto vNEW vOLD
git push origin NEW NEW:refs/tags/vNEW
```

The fork's tags on GitHub have upstream's names but point at the fork's commits. Local tags have to be
upstream's for the rebase to work, which is what `--force` is for, and why the last line creates the
fork's tag only on GitHub.

New files cannot conflict. In the files that can, keep upstream's code and put the fork's values back in:

- The motion touches `PaletteWindowController.swift` (`SpotlightPalettePanel`, `isPresented`,
  `surfaceFrame`, the margin and the `stretch`), `PalettePanel.swift` (no longer `final`) and
  `MenuPanel.swift` (`anchorFrame(for:)`).

Git cannot flag this one: a `.belowControl` rectangle has to be in window coordinates. Upstream's Actions
menu for compact widgets, added after 0.23.0, builds one by hand from zero, so it needs
`SpotlightPalettePanel.margin` added to its x and y.
