# Action identity and collision policy

Capture native slots, bindings, and UI frames as independent observations. Never equate a frame, key, macro name, icon or slot number with another identity merely because values match. Preserve all observations, including conflicts.

Account scope is implicit in account-wide SavedVariables; the backup path supplies account identity. Record character GUID, realm, character, specialization and talent configuration. Record frame name, parent, action slot, binding command and keys, readable secure attributes, click targets, and verifiable ownership evidence. Do not infer ownership from a frame name alone.

States: EMPTY (confirmed native slot empty), ASSIGNED (native action observed), EXTERNAL (explicit external action evidence), INACCESSIBLE (API error or secret value), UNKNOWN (insufficient evidence). Native slot emptiness never establishes visible button emptiness. Keep raw values and per-field read status. Never serialize secret values.

Frame names can collide across sessions; preserve separate observations and report duplicate names and shared slots without assuming they are errors. Unnamed frames have snapshot-local identifiers only. Binding commands and click targets are evidence, not proof of addon ownership.

Export is read-only, outside combat. Restoration must preview changes, skip ambiguous or inaccessible targets, and never silently resolve collisions. No restoration until tested separately.

Initial diagnostic coverage: named and unnamed Button frames with observable action attributes, action fields, or explicit CLICK bindings. Arbitrary custom Lua handlers and protected or hidden data may be undiscoverable. Account names are not queried from the game. Personal snapshots belong in private backups, never this public repository.
