-- Tests for the daily streak (src/server/Streak.luau, Config.DailyRewards).
-- CI runs them with the Luau command line: luau tests/Streak.spec.luau

local Config = require("../src/shared/Config")
local Streak = require("../src/server/Streak")

local failed, passed = 0, 0
local function check(name: string, ok: any, detail: any?)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end

local r = Config.DailyRewards
local HOUR = 3600
local cooldown, breakAt = Config.DailyCooldownHours, Config.StreakBreakHours

-- when a visit counts as the next day of the streak
check("a first visit starts the streak at day 1", Streak.advance(0, 0, 1e9, cooldown, breakAt) == 1)
check("no reward inside the cooldown", Streak.advance(1e9, 3, 1e9 + (cooldown - 1) * HOUR, cooldown, breakAt) == nil)
check("the cooldown's end continues the streak", Streak.advance(1e9, 3, 1e9 + cooldown * HOUR, cooldown, breakAt) == 4)
check("coming back just inside the break continues it", Streak.advance(1e9, 3, 1e9 + breakAt * HOUR, cooldown, breakAt) == 4)
check("missing the break window restarts at day 1", Streak.advance(1e9, 9, 1e9 + breakAt * HOUR + 60, cooldown, breakAt) == 1)

-- days 1-7 pay exactly what they did before milestones existed
local mult, perMinute = 2, 150
local same = true
for day = 1, 7 do
	local old = math.max(r.cash[day] * mult, perMinute * r.minutes[day])
	local amount, title = Streak.reward(r, day, mult, perMinute)
	if amount ~= old or title ~= nil then
		same = false
	end
end
check("days 1-7 pay the larger of cash x multiplier and minutes of income, as before", same)
local day7 = Streak.reward(r, 7, mult, perMinute)
check("a day past the table pays the last day's reward", Streak.reward(r, 10, mult, perMinute) == day7)

-- milestones: a bigger bonus on exactly day 14 and day 30
local milestoneDays = {}
for day in r.milestones do
	table.insert(milestoneDays, day)
end
table.sort(milestoneDays)
check("milestones on days 14 and 30", #milestoneDays == 2 and milestoneDays[1] == 14 and milestoneDays[2] == 30,
	table.concat(milestoneDays, ","))
local d13, t13 = Streak.reward(r, 13, mult, perMinute)
local d14, t14 = Streak.reward(r, 14, mult, perMinute)
local d15 = Streak.reward(r, 15, mult, perMinute)
local d30, t30 = Streak.reward(r, 30, mult, perMinute)
check("day 13 has no milestone", t13 == nil)
check("day 14 pays its bonus on top of the day's reward", t14 ~= nil and d14 > d13, ("%s vs %s"):format(d14, d13))
check("the day-14 bonus alone is worth more than a day-7 reward", d14 - d13 > day7)
check("day 15 goes back to the normal reward", d15 == d13)
check("day 30 pays the biggest bonus", t30 ~= nil and d30 > d14)
check("a milestone pays in income minutes for a rich garage too",
	Streak.reward(r, 14, 1, 1e6) - Streak.reward(r, 13, 1, 1e6) >= 1e6 * r.milestones[14].minutes)

-- the message can say how far away the next bonus is
check("from day 1 the next bonus is day 14", Streak.nextMilestone(r, 1) == 14)
check("on day 14 the next bonus is day 30", Streak.nextMilestone(r, 14) == 30)
check("after day 30 there is no next bonus", Streak.nextMilestone(r, 30) == nil)

-- the table itself
local rising = true
for day = 2, #r.cash do
	if r.cash[day] <= r.cash[day - 1] or r.minutes[day] <= r.minutes[day - 1] then
		rising = false
	end
end
check("each day of the week pays more than the day before", rising)
check("cash and minutes cover the same days", #r.cash == #r.minutes)
local afterWeek = true
for day, m in r.milestones do
	if day <= #r.cash or m.cash <= 0 or m.minutes <= 0 or m.title == "" then
		afterWeek = false
	end
end
check("milestones come after the first week and are well formed", afterWeek)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("Streak.spec: " .. failed .. " failed")
end
