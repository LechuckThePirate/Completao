local _, ns = ...

-- Hand fixes over the generated data of TBC (Data/TBC/Generated/*); the ones shared with the other clients are in
-- Data/Classic/Overrides.lua. No generator overwrites this file.

-- "OLD Darkmoon Cards - Beasts": a leftover of the old Darkmoon card turn-ins, with no giver, level or objective.
ns.PatchQuest(7906, { hidden = true })
