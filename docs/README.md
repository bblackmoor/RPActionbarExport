# Developer documentation

## Architecture

The addon is implemented in `RPActionbarExport/RPActionbarExport.lua`. The TOC declares account-wide SavedVariables `RPAXDB`. Snapshots are grouped by character GUID, specialization and active talent configuration. Schema 4 records slot IDs, action identities, metadata and diagnostic observations. Export scans native slots 1–180 plus discovered button slots. Inaccessible native slots abort export; diagnostic failures do not invalidate native slot capture.

## Bar mapping

Each bar has 12 slots.

| Bar | Native slots |
| --- | --- |
| 1 | 1–12 |
| 2 | 61–72 |
| 3 | 49–60 |
| 4 | 25–36 |
| 5 | 37–48 |
| 6 | 145–156 |
| 7 | 157–168 |
| 8 | 169–180 |
| 9 | 13–24 |
| 10 | 109–120 |

## Restoration

Import resolves collection identities and existing macros, uses the appropriate pickup API and calls PlaceAction. Empty sources are skipped. Non-toy placement checks for a changed destination or matching original action; this is not strict identity verification for every action type. Toy placement uses the Toy Box API first and item pickup as fallback, checks destination identity and attempts rollback on unexpected swaps. A failed rollback stops import. Toy-only imports skip occupied destinations. Up to 20 import logs are retained in RPAXDB.toyImports.

## Testing

Review the Lua tests under scripts/ and run them with a compatible Lua interpreter. Mock tests cannot establish live client behavior. In Retail, test exports and imports outside combat using a disposable destination layout. Check all ten bars, empty source preservation, occupied destination replacement, missing macros, collected mounts, pets and toys. Verify toy-only imports leave occupied slots untouched and inspect toylog. Reload to verify persistence. Never publish personal SavedVariables; diagnostic records can include macro bodies, character identifiers and bindings.

## Versioning

The repository uses commit-based build numbering through its local Git hooks. Review the TOC and changelog when preparing a release.

See [design notes](../DESIGN.md) for the original diagnostic design and [user documentation](../README.md) for commands.

**AI disclaimer:** AI-assisted tools were used in development. The author reviewed and approved the code and documentation and remains responsible for the project.
