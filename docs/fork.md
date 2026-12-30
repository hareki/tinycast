# This fork

This branch is an upstream release plus a palette that looks like Raycast 2 and shows and hides like
macOS Spotlight. Where this page and another one disagree, this page is right: the others keep upstream's
text so that they merge cleanly.

## The look

The values come from the stylesheet inside Raycast 2.18.1 and were checked on screen in Dark, at Large.
Upstream already follows Raycast closely, so the sizes and colors are mostly changed numbers in `Theme.swift`.

- **Window.** `Palette/PaletteMaterial.swift` puts AppKit's `.popover` material where upstream has Liquid
  Glass. With upstream's `panelScrim` over it, it gives the same pixels as Raycast's window over any
  backdrop. The footer's buttons and the menus stay Liquid Glass, as in Raycast.
- **Interface Size.** Upstream's three sizes are Raycast's: 750 × 475 at 1, 1.1 and 1.2. Raycast does not
  scale corners, so `metrics.radius` no longer does either.
- **Text levels.** `PaletteEnvironment.swift` sets primary, secondary and tertiary to white at 100, 60 and
  40 percent, as the system's are dimmer. SwiftUI's `Text.foregroundStyle(.secondary)` ignores that, so
  `DesignSystem/RaycastDetails.swift` replaces it for the whole module.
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
- The look is mostly numbers in `DesignSystem/`, with a few lines each in `RootPaletteView.swift` and most
  features' views. The larger edits are `ClipboardView.swift`, `ExtensionFormView.swift`, the quicklink,
  snippet and custom command editors, and `Windows/Dialog/`.

Git cannot flag this one: a `.belowControl` rectangle has to be in window coordinates. Upstream's Actions
menu for compact widgets, added after 0.23.0, builds one by hand from zero, so it needs
`SpotlightPalettePanel.margin` added to its x and y.
