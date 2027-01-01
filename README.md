# rr-dupe-finder

A [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod for **Retro Rewind: Video Store Simulator** that finds and locates duplicate movies in your store, so you can sell the extras and keep a clean, unique collection.

The in-game computer only tells you how many copies of one SKU you own at a time, and only if you type the code in by hand. This mod scans your whole store at once and tells you exactly what is duplicated and where each copy is.

> **Game:** Retro Rewind: Video Store Simulator (Unreal Engine 5.4)
> **Framework:** UE4SS v3.0.1

---

## Features

- Scans every cassette in the store with a single keypress.
- Groups them by SKU and flags anything you own 2 or more of.
- Shows the **movie title** of each duplicated cassette (falls back to the raw SKU if a title can't be read).
- **Marks only the *extra* copies to sell** — a downward **arrow** hovers over each pile of duplicates (and/or an outline on each box; configurable via `MarkerStyle`), leaving one copy of each movie unmarked as your keeper, so you can sell everything marked and still keep a complete, unique collection. Backstock and rented copies are listed but never marked.
- **One marker per pile** (nearby copies are grouped), plus a hotkey (**F7**) to clear all markers.
- Breaks every duplicated movie into **sellable / backstock / rented** so you know exactly what you can move.
- Reports the world coordinates of every sellable copy so you can track them down.
- Tells you how many extra copies you could sell in total (rented copies excluded — you can't sell those).
- Scanning is read-only and does not modify your save data.
- Bulk sale of supported marked copies, enabled by default; see below.
- Toggle individual shelf exclusions with **F9**; excluded copies are not selected or sold.

## Roadmap

- [x] Show movie titles instead of raw SKU numbers.
- [x] Highlight duplicate cassettes in-world — a downward **arrow** over each pile (and/or a box outline), one marker per shelf.
- [x] Exclude cassettes currently rented out by customers (you can't sell those).
- [x] Config file: copy threshold, marker style, and a clear keybind (**F7**).
- [ ] On-screen list with direction and distance to each duplicate.

---

## Requirements

- **UE4SS v3.0.1** must be installed first. Follow the install instructions on the [UE4SS Nexus page](https://www.nexusmods.com/retrorewindvideostoresimulator/mods/52).

## Installation

1. Make sure UE4SS is installed and working.
2. Copy the `RR Dupe Finder` folder into your mods directory:
   ```
   <SteamLibrary>\steamapps\common\RetroRewind\RetroRewind\Binaries\Win64\ue4ss\Mods\
   ```
   The folder must contain an empty `enabled.txt` and a `Scripts\main.lua`.
3. Launch the game and load your save.

## Usage

1. Load a save with your store stocked.
2. Press **F6** to scan. An alert shows how many duplicates are selected. Each *extra* duplicate is marked in-world — by default a downward **arrow** hovers over each pile of duplicates, leaving one copy of each movie unmarked as your keeper, so you can sell everything marked and keep a complete, unique collection. Press **F6** again to refresh, or **F7** (or `rrdupe clear` in the UE4SS console) to remove all markers and clear the selection.
3. Read the report.

Look at a supported shelf (or a cassette on it) and press **F9** to exclude it; press
**F9** again to include it. This clears the current selection and any sale preview; press
**F6** to scan again. Exclusions take effect immediately but are only saved when the game
successfully saves; exiting without saving discards changes. They are stored separately per
save in files in the mod's `Scripts` folder, not inside the game's save file, so keep those
files alongside any save backups. They identify shelves by class, position
and rotation: if a shelf is moved or replaced, check its exclusion and toggle it again.
On an **F6** scan, excluded shelves get an upward arrow; duplicate markers point downward.
**F7** clears both kinds of marker.

The report lists each duplicated movie by title (or its SKU if the title can't be read), its copy count, a breakdown of how many copies are sellable / in backstock / currently rented out, and the world coordinates of every sellable copy — with one copy of each marked `<- KEEP this one` (your keeper) and the rest being the extras to sell. It finishes with a total of how many extra copies you can sell (rented copies excluded). You can also trigger a scan by typing `rrdupe` in the UE4SS console.

### Configuration

Options live in `RR Dupe Finder\Scripts\config.lua`:
- `MarkerStyle` — `"both"` (default), `"outline"` (box only), or `"beacon"` (arrow only).
- `MinCopies` — how many copies counts as a duplicate (default 2).
- `ScanKey` / `ClearKey` — scan (**F6**) and clear (**F7**) keys.
- `ExcludeShelfKey` — toggle the shelf under the crosshair (default **F9**).
- `SaleEnabled` — enable bulk sales (default `true`); set to `false` to disable the sell key.
- `SellKey` — preview and confirm sales (default **F8**).
- `GameSalePriceCents` — fixed payout per video game in cents (default `500`, or $5.00).
- `IncludeStoreShelves` — include copies on regular movie and game shelves in markers and
  bulk sales (default `true`).
- `IncludeStorageShelves` — include placed copies on back-storage cartridge shelves in
  markers and bulk sales (default `true`).
- `IncludeDisplayShelves` — include copies on display shelves (default `false`).
- `IncludeNewReleases` — include copies on new-release shelves (default `false`).
- `IncludeSalesBin` — include clearance/sales-bin copies in the selection and markers (default `false`); bulk sale does not support them.
- `BeaconScale` / `BeaconZOffset` / `BeaconClusterRadius` — arrow size, hover height, and how aggressively nearby copies merge into one marker.

### Bulk sale

Back up your save first. This feature modifies inventory and money. Bulk sales of movies and
games have been tried in-game; newly enabled display and new-release shelves need in-game testing.

Selling is blocked, with an on-screen message saying why, while:
- the store is open (this message takes priority);
- the return station holds any returns;
- an employee assigned to returns is holding something or has items in their basket.

Leave
`KeepOneCopy` and `ExcludeRented` enabled. Press **F6** to scan, then **F8** to preview
the number of copies and total payout in the UE4SS log and see a confirmation prompt.
Press **F8** again to confirm and see the completed sale total;
**F7** or a new scan cancels. Remove the separate RR Sale Trace and RR Single Trash Test
mods first, because their keybindings conflict.

If upgrading an older configuration, replace `ExperimentalSaleEnabled` with `SaleEnabled`.
If a HUD notification cannot be displayed, the message and error are written to the UE4SS log.

Regular store shelf copies remain in the report but are not marked or sold when
`IncludeStoreShelves` is `false`. To select only back-storage copies, leave
`IncludeStorageShelves` enabled and disable the other shelf and sales-bin options.

Display, new-release, and back-storage cartridge shelf copies remain in the report but
are not marked or sold unless their respective `IncludeDisplayShelves`,
`IncludeNewReleases`, or `IncludeStorageShelves` option is enabled. Test newly enabled
shelf types on a disposable save first.

Clearance/sales-bin copies also remain in the report but are only selected and marked when
`IncludeSalesBin` is enabled. They are never eligible for bulk sale.

Only marked, non-rented copies in supported `Shelf_Movie` or `Shelf_Game` containers, and
optionally display, new-release, and `Storage_Cartridge` containers, are eligible. Held
items, clearance-bin items, unsupported shelves, unplaced backstock, and unreadable states are
skipped; check the log for reasons. A scan that could not read every cassette, a changed
inventory or a changed price prevents the sale. Movie payouts use the
game's sale-price function; video games use `GameSalePriceCents`. This uses the game's
trash-completion and money-change functions, not a customer transaction, so it may not
update sale statistics or quests. If a sale stops partway through, check the log, inventory,
and balance before retrying; an item can be removed without payment if an error occurs.

### Seeing the output

All output is written to the UE4SS log at:
```
...\Binaries\Win64\ue4ss\UE4SS.log
```

To read the report live in-game instead, enable the console overlay in `UE4SS-settings.ini`:
```ini
[Debug]
GuiConsoleEnabled = 1
```

---

## How it works

Each cassette is the Blueprint actor `Cartridge_Base_C`, with its SKU and title stored in a nested Blueprint struct. Movies read from `BoxData`; video games read from `GameData` and use the video-game cartridge outline instead of the VHS shell. The mod uses UE4SS's `FindAllOf` to grab every loaded cartridge, reads each SKU and title, groups them, and reports any SKU that appears more than once along with each actor's location. For duplicates physically placed on a shelf, it spawns a downward **arrow** above each pile (nearby copies are grouped into one marker) and/or a bright outline over each cartridge — your choice via `MarkerStyle` — so you can find them at a glance.

Detection covers every cassette currently loaded in the level, except those on the tape dealer's and video game shop's displays or in the return station, which are always ignored: they are never counted, marked or sold. Copies still in the store but reserved for a customer are detected (via their in-game Reserved sticker) and flagged as **rented**, so they're listed for reference but never highlighted or counted toward your sellable total — you can't sell those.

---

## Compatibility

- Scanning is read-only. Bulk sales change inventory and money.
- Should not conflict with other UE4SS Lua mods.

## Development

See [`CLAUDE.md`](./CLAUDE.md) for the full technical context: the game's data model, the UE4SS API surface used, known gotchas, and the dev/test loop.

## Credits

- **UE4SS-RE** for the scripting framework.
- The **SKU QoL** mod, which the cassette SKU read path was derived from.
- The **LineTraceMod** reference for UE4SS camera and Kismet library usage.

## License

Licensed under the **GNU General Public License v3.0**. See [`LICENSE`](./LICENSE).
