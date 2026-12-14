--!strict
-- The daily streak (Config.DailyRewards). STUB: the tests in tests/Streak.spec.luau must
-- fail against this before the real rules replace it.

local Streak = {}

export type Milestone = { cash: number, minutes: number, title: string }
export type Rewards = { cash: { number }, minutes: { number }, milestones: { [number]: Milestone } }

function Streak.advance(lastDaily: number, streak: number, now: number, cooldownHours: number, breakHours: number): number?
	local since = (now - lastDaily) / 3600
	if since < cooldownHours then
		return nil
	end
	return if since <= breakHours then streak + 1 else 1
end

function Streak.reward(r: Rewards, streak: number, mult: number, perMinute: number): (number, string?)
	local day = math.clamp(streak, 1, #r.cash)
	return math.max(r.cash[day] * mult, perMinute * r.minutes[day]), nil
end

function Streak.nextMilestone(_r: Rewards, _streak: number): number?
	return nil
end

return Streak
