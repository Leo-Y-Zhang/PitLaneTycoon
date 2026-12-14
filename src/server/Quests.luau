--!strict
-- Daily quests (Config.Quests). STUB: tests/Quests.spec.luau must fail against this before
-- the real rules replace it.

local Quests = {}

export type Quest = { id: string, kind: string, n: number, tier: string, text: string, minutes: number, floor: number, needs: string? }
export type Counters = { [string]: number }
export type State = { day: number, ids: { string }, base: { [string]: number }, done: { [string]: boolean }, bonus: boolean }

Quests.Kinds = { "banks", "laps", "crew", "rares" }
Quests.Tiers = { "easy", "medium", "hard" }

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

function Quests.pick(_pool: { Quest }, _day: number, _can: { [string]: boolean }): { string }
	return {}
end

function Quests.refresh(state: State?, day: number, _pool: { Quest }, _counters: Counters, _can: { [string]: boolean }): State
	if state and state.day == day then
		return state
	end
	return { day = day, ids = {}, base = {}, done = {}, bonus = false }
end

function Quests.progress(q: Quest, _state: State, _counters: Counters): (number, number)
	return 0, q.n
end

function Quests.complete(_state: State, _pool: { Quest }, _counters: Counters): ({ Quest }, boolean)
	return {}, false
end

return Quests
