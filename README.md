# RP Actionbar Export

**RP Actionbar Export** copies action bar assignments between characters, specializations and talent loadouts in Retail World of Warcraft. Copy a single bar or restore an entire saved snapshot without rearranging every button by hand.

## Features

- Capture native action slots, including hidden pages and discovered additional slots.
- Restore individual bars or complete snapshots.
- Attempt to restore spells, items, existing macros, mounts, companion pets and toys.
- Fill missing toys without replacing occupied buttons.
- Record diagnostic information about action buttons and bindings.

## Installation

Download the [source repository](https://github.com/bblackmoor/RPActionbarExport) and copy its inner `RPActionbarExport` folder to:

```text
World of Warcraft/_retail_/Interface/AddOns/RPActionbarExport/
```

Enable the addon at character selection. No separate libraries are required.

## Using RP Actionbar Export

1. On the source character or specialization, run `/rpax export` outside combat.
2. Switch to the destination character or specialization.
3. Export the destination first if you want a backup of its current assignments.
4. Run `/rpax list` and identify the source snapshot number.
5. For example, run `/rpax preview 1 bar 3` to check bar 3 of snapshot 1.
6. Run `/rpax import 1 bar 3` to copy that bar. Repeat for other bars as needed.

Imports apply immediately. Occupied source slots may replace destination actions; empty or missing source slots leave destination actions alone. Omit the bar argument to import the complete snapshot. Clear your cursor before importing.

Snapshot numbers select the latest snapshot for each character, specialization and loadout. Check the list again after exporting. Reload or log out to save snapshots to disk.

### Restoring missing toys

Run `/rpax toys 2` to fill empty toy destinations from snapshot 2, or `/rpax toys 2 bar 3` to limit the operation to bar 3. Use `/rpax toylog` to inspect the latest import's toy results.

## Commands

| Command | Action |
| --- | --- |
| `/rpax` | Show command help |
| `/rpax export`, `/rpax scan` | Save a snapshot and diagnostic observations |
| `/rpax list` | List snapshot groups |
| `/rpax preview N [bar B]` | Show occupied slot count |
| `/rpax import N [bar B]` | Restore assignments immediately |
| `/rpax toys N [bar B]` | Fill empty toy destinations only |
| `/rpax toylog` | Show latest toy import results |

Bars 1–8 follow Blizzard Edit Mode numbering; bars 9–10 follow EllesmereUI numbering. Bar 1 uses its base page.

## Known limitations

Export and import require being outside combat. Actions must be available to the destination character and accessible through Blizzard's APIs. Macros must already exist with matching names and bodies. Collection restoration is best effort; inspect the reported failures. Mount restoration may reset Mount Journal filters and search. Custom addon buttons and keybindings are observed for diagnostics, not recreated. Preview reports counts rather than guaranteeing successful placement. Import is an overlay, not an exact replacement or undo operation.

## Development

See [developer documentation](docs/README.md), [design notes](DESIGN.md) and [changelog](CHANGELOG.md).

---

**AI disclaimer:** AI-assisted tools were used in development. The author reviewed and approved the code and documentation and remains responsible for the project.

Copyright © 2026 Brandon Blackmoor (<bblackmoor@blackgate.net>)

Licensed under [GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.en.html)

Source: [bblackmoor/RPActionbarExport](https://github.com/bblackmoor/RPActionbarExport)
