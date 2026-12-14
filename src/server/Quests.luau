--!strict
-- Daily quests (Config.Quests): three a day, one per tier, the same in every server for the
-- same UTC day. Progress counts from the counters at the start of the day, so the quests need
-- no hooks of their own: the server passes its all-time counters (banks, clean laps, crew
-- hired, rare parts collected) and pays what `complete` reports. Pure Luau, so
-- tests/Quests.spec.luau checks it in CI.

local Quests = {}

export type Quest = { id: string, kind: string, n: number, tier: string, text: string, minutes: number, floor: number, needs: string? }
export type Counters = { [string]: number }
-- saved with the player: plain numbers, strings and booleans only
export type State = { day: number, ids: { string }, base: { [string]: number }, done: { [string]: boolean }, bonus: boolean }

Quests.Kinds = { "banks", "laps", "crew", "rares" }
Quests.Tiers = { "easy", "medium", "hard" }

-- the UTC day number of a time in seconds (os.time), so every server agrees on "today"
function Quests.day(t: number): number
	return t // 86400
end

function Quests.find(pool: { Quest }, id: string): Quest?
	for _, q in pool do
		if q.id == id then
			return q
		end
	end
	return nil
end

-- Today's quests: for each tier, one of the quests the player can do, chosen by the day
-- alone (so every server shows the same ones), stepping through the tier day by day.
function Quests.pick(pool: { Quest }, day: number, can: { [string]: boolean }): { string }
	local ids: { string } = {}
	for t, tier in Quests.Tiers do
		local options: { Quest } = {}
		for _, q in pool do
			if q.tier == tier and (q.needs == nil or can[q.needs] == true) then
				table.insert(options, q)
			end
		end
		if #options > 0 then
			table.insert(ids, options[(day * 7 + t * 3) % #options + 1].id)
		end
	end
	return ids
end

-- The quests state for `day`: the same table while the day lasts, a new one (today's quests,
-- counting from the current counters) when the day has changed or there was none.
function Quests.refresh(state: State?, day: number, pool: { Quest }, counters: Counters, can: { [string]: boolean }): State
	if state and state.day == day then
		return state
	end
	local base: { [string]: number } = {}
	for _, kind in Quests.Kinds do
		base[kind] = counters[kind] or 0
	end
	return { day = day, ids = Quests.pick(pool, day, can), base = base, done = {}, bonus = false }
end

-- how far along a quest is today, and what it needs
function Quests.progress(q: Quest, state: State, counters: Counters): (number, number)
	local have = (counters[q.kind] or 0) - (state.base[q.kind] or 0)
	return math.clamp(have, 0, q.n), q.n
end

-- The quests finished since the last call (each reported once, and marked done in `state`),
-- and whether all of today's are now done for the first time (the bonus, also once).
function Quests.complete(state: State, pool: { Quest }, counters: Counters): ({ Quest }, boolean)
	local finished: { Quest } = {}
	for _, id in state.ids do
		local q = Quests.find(pool, id)
		if q and not state.done[id] then
			local have, need = Quests.progress(q, state, counters)
			if have >= need then
				state.done[id] = true
				table.insert(finished, q)
			end
		end
	end
	local all = #state.ids > 0
	for _, id in state.ids do
		if not state.done[id] then
			all = false
		end
	end
	local bonus = all and not state.bonus
	if bonus then
		state.bonus = true
	end
	return finished, bonus
end

return Quests
