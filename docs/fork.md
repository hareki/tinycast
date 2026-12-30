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
./Scripts/build-fork.sh --install   # also replaces /Applications/Tinycast.app, reopened if it was running
```

It needs the [self-signed identity](signing.md#1-create-the-tinycast-self-signed-identity-once). The
bundle ID `dev.hareki.tinycast` keeps settings, history, Keychain items and privacy grants apart from
the official app. It also turns the updater off, since `ReleaseChannel` knows only upstream's IDs.

Both apps install to the same path, so remove the official one first. If it came from Homebrew, run
`brew uninstall tinycast` before installing the fork: afterwards, that command deletes the fork.

## Moving to a new upstream release

`main` is upstream's latest stable release with the fork's commits on top, and never upstream's `main`.
Two functions in [hareki/dotfiles](https://github.com/hareki/dotfiles) keep it that way:

- `sync-forks` rebases `main` onto a new release that isn't a prerelease, force-pushes it, and tags it on
  GitHub under upstream's name, such as `v0.23.0`.
- `build tinycast` then fetches upstream's tags and runs `build-fork.sh --install`.

If the rebase conflicts, `sync-forks` leaves it started in the clone. Finish it there and run
`git push --force-with-lease`. The next `sync-forks` adds the tag.

The fork's tags on GitHub have upstream's names but point at the fork's commits. Local tags have to be
upstream's, since `build-fork.sh` reads the version from them:

```sh
git fetch --force upstream 'refs/tags/v*:refs/tags/v*'
```

New files cannot conflict. In the files that can, keep upstream's code and put the fork's values back in:

- The motion touches `PaletteWindowController.swift` (`SpotlightPalettePanel`, `isPresented`,
  `surfaceFrame`, the margin and the `stretch`), `PalettePanel.swift` (no longer `final`) and
  `MenuPanel.swift` (`anchorFrame(for:)`).

Git cannot flag this one: a `.belowControl` rectangle has to be in window coordinates. Upstream's Actions
menu for compact widgets, added after 0.23.0, builds one by hand from zero, so it needs
`SpotlightPalettePanel.margin` added to its x and y.
