# This fork

This branch is an upstream release plus a palette that looks like Raycast 2 and shows and hides like
macOS Spotlight. Where this page and another one disagree, this page is right: the others keep upstream's
text so that they merge cleanly.

## The look

The values come from the stylesheet inside Raycast 2.18.1 and were checked on screen in Dark, at Large.
Upstream already follows Raycast closely, so the sizes and colors are mostly changed numbers in `Theme.swift`.

- **Window.** `Palette/PaletteMaterial.swift` tints upstream's Liquid Glass with `paletteTint`, and the
  window has no `panelScrim`. The recipe is that of Ardia's command bar, which stays readable over anything:
  regular glass with a tint at 70 percent. Its color is Raycast's black instead of Ardia's gray. In Dark, a
  test window with it measured 14, 38 and 43 out of 255 over black, mid gray and white. Raycast's own
  recipe, AppKit's `.popover` material under `panelScrim`, measured 14, 45 and 81. macOS's own Liquid Glass
  tint setting, 0.7 at the time, changes these numbers. The footer's buttons, the menus and the dialogs keep
  plain glass, as in Raycast.
- **The tint's color.** In Dark it must not be an exact gray or black. macOS draws a tint without any hue far
  darker than asked and lets the backdrop change it, so `#0A0A0B` has one level more blue. To make the window
  lighter, raise the color and keep the strength.
- **Interface Size.** Upstream's three sizes are Raycast's: 750 × 475 at 1, 1.1 and 1.2. Raycast does not
  scale corners, so `metrics.radius` no longer does either.
- **Text levels.** `PaletteText` in `DesignSystem/RaycastDetails.swift` sets primary, secondary and
  tertiary to white at 100, 60 and 40 percent, as the system's are dimmer. SwiftUI's
  `Text.foregroundStyle(.secondary)` ignores that, so the same file replaces it for the whole module.
- **Previews.** `DetailsPane` in `RaycastDetails.swift` gives every preview the same 216-point height and
  lets the facts under it scroll away below the footer. `DetailsText` is the text variant, and
  `InfoSection` draws the facts from the rows each feature builds. A copied picture file is shown at its
  own size, and one that ImageIO can't read, such as an SVG, the way Quick Look draws it.
- **Dialogs.** `DialogPanel.place(over:raisedBy:)` centers a dialog on the palette it belongs to. Without
  an open palette, it stays in the middle of the screen, as upstream has it.
- **Forms.** `FormControls.swift` holds the checkbox, the chevron, the icon slot, the error line, the ring
  around a field, `FormColumn`, the margins of an editor's rows, and `FormOptions`, the checkboxes under
  them. An extension form is one column with its titles on the left. One that asks for `columns` or a
  `columnSpan` keeps upstream's grid.
- **Left as upstream has it.** The compact bar, though its height and text follow the header's, the system
  font where Raycast has Inter, and two things Raycast leaves out: checkmarks in menus and the link under
  a quicklink's name.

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

## The Spotlight key

The Spotlight key (F4 without fn) opens the palette, or closes it from any of its screens. The launcher's
own shortcut goes back to the launcher from another screen first, and still works beside it.

- **Why a tap.** macOS binds the key, whose code is 177, to a shortcut that System Settings does not list
  and that answers before any app's. `SpotlightKeyTap` deletes the press before macOS gets it. Without
  Tinycast running, the key opens Spotlight again.
- **Its own thread.** All typing waits for a tap that can delete key presses, so this one stays off the main
  thread, as upstream's `CommandEscapeTap` does.
- **Password fields.** While one has focus, macOS hides key presses from every tap, so the key opens
  Spotlight there.

## The pinch

Pinching with thumb and three fingers opens the palette and spreading them closes it, in step with the
fingers, as Spotlight does for Apps. That gesture stays on in System Settings, and the palette takes its
events before macOS does. With the palette closed, a spread still shows the desktop, and the pinch after
that brings the windows back.

- **The events.** `PalettePinch` reads them from private fields. `PalettePinchTap` holds them back until
  they show a direction, then keeps or hands on all of them, because macOS gets stuck on half a gesture.
- **The numbers.** `PalettePinchSession` has Spotlight's travel, its give past both ends and how little is
  enough to finish: a quarter of the way in or a fifth of the way out. `SpotlightPalettePanel` has the
  looks in between (`hold(at:)`) and the spring once the fingers let go. They come from the code of
  Spotlight in macOS 27.3.1. Recorded under the same pinches, the two differed by at most 0.001 in scale
  and 0.01 in opacity wherever the fingers paused.
- **The keyboard.** A palette on its way in is in front but not key, so typing stays where it was until
  the fingers let go.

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
- The look is mostly numbers in `DesignSystem/`, with a few lines each in `RootPaletteView.swift` and most
  features' views. The larger edits are `ClipboardView.swift`, `ExtensionFormView.swift`, the quicklink,
  snippet and custom command editors, and `Windows/Dialog/`.
- The Spotlight key adds a few lines to `AppCore.swift` and `PaletteCoordinator.swift`.
- The pinch adds a few lines to those two and to `PaletteWindowController.swift`.

Git cannot flag this one: a `.belowControl` rectangle has to be in window coordinates. Upstream's Actions
menu for compact widgets, added after 0.23.0, builds one by hand from zero, so it needs
`SpotlightPalettePanel.margin` added to its x and y.
