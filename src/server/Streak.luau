--!strict
-- The daily streak (Config.DailyRewards): whether a visit counts as the next day, what that
-- day pays, and the milestone bonuses after the first week. Pure Luau, so
-- tests/Streak.spec.luau checks it in CI.

local Streak = {}

export type Milestone = { cash: number, minutes: number, title: string }
export type Rewards = { cash: { number }, minutes: { number }, milestones: { [number]: Milestone } }

-- The streak after a visit at `now` (seconds), or nil while the last reward is too recent:
-- the next day once the cooldown has passed, day 1 again after the break.
function Streak.advance(lastDaily: number, streak: number, now: number, cooldownHours: number, breakHours: number): number?
	local since = (now - lastDaily) / 3600
	if since < cooldownHours then
		return nil
	end
	return if since <= breakHours then streak + 1 else 1
end

-- What day `streak` pays: the larger of cash x multiplier and minutes of income (days past
-- the table pay its last day), plus the bonus of a milestone on exactly that day, worked out
-- the same way. Returns the amount and the milestone's title, if any.
function Streak.reward(r: Rewards, streak: number, mult: number, perMinute: number): (number, string?)
	local day = math.clamp(streak, 1, #r.cash)
	local amount = math.max(r.cash[day] * mult, perMinute * r.minutes[day])
	local milestone = r.milestones[streak]
	if milestone then
		return amount + math.max(milestone.cash * mult, perMinute * milestone.minutes), milestone.title
	end
	return amount, nil
end

-- The next milestone day after `streak`, or nil when none is left.
function Streak.nextMilestone(r: Rewards, streak: number): number?
	local best: number? = nil
	for day in r.milestones do
		if day > streak then
			if best == nil then
				best = day
			elseif day < best then
				best = day
			end
		end
	end
	return best
end

return Streak
