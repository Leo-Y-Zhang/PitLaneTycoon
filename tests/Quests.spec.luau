-- Tests for daily quests (src/server/Quests.luau, Config.Quests).
-- CI runs them with the Luau command line: luau tests/Quests.spec.luau

local Config = require("../src/shared/Config")
local Quests = require("../src/server/Quests")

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

local pool = Config.Quests.pool
local DAY = 86400
local open = { crew = true }
local closed = { crew = false }

-- the pool
do
	local kinds, tiers, ids = {}, {}, {}
	for _, kind in Quests.Kinds do
		kinds[kind] = true
	end
	for _, tier in Quests.Tiers do
		tiers[tier] = true
	end
	local wellFormed, bad = true, nil
	local unique = true
	local freeInTier = {}
	for _, q in pool do
		if not (kinds[q.kind] and tiers[q.tier] and q.n > 0 and q.minutes > 0 and q.floor > 0 and q.text ~= "" and q.id ~= ""
			and (q.needs == nil or q.needs == "crew")) then
			wellFormed, bad = false, q.id
		end
		if ids[q.id] then
			unique = false
		end
		ids[q.id] = true
		if q.needs == nil then
			freeInTier[q.tier] = (freeInTier[q.tier] or 0) + 1
		end
	end
	check("every quest is well formed", wellFormed, bad)
	check("quest ids are unique (they are saved)", unique)
	local everyTier = true
	for _, tier in Quests.Tiers do
		if (freeInTier[tier] or 0) < 2 then
			everyTier = false
		end
	end
	check("every tier has at least two quests a brand-new player can do", everyTier)
end

-- the day
check("the day is the UTC day number", Quests.day(0) == 0 and Quests.day(DAY - 1) == 0 and Quests.day(DAY) == 1)
check("days count from 1970 like os.time", Quests.day(1797206400) == 20801)

-- today's three
local function tierOf(id: string): string?
	local q = Quests.find(pool, id)
	return q and q.tier
end
do
	local ok, detail = true, nil
	for day = 20000, 20060 do
		local ids = Quests.pick(pool, day, open)
		if #ids ~= 3 or tierOf(ids[1]) ~= "easy" or tierOf(ids[2]) ~= "medium" or tierOf(ids[3]) ~= "hard" then
			ok, detail = false, ("day %d: %s"):format(day, table.concat(ids, ","))
		end
	end
	check("each day has one easy, one medium and one hard quest", ok, detail)
end
do
	local a, b = Quests.pick(pool, 20123, open), Quests.pick(pool, 20123, open)
	check("the same day picks the same quests (every server agrees)", table.concat(a, ",") == table.concat(b, ","))
	local seen = { {}, {}, {} }
	for day = 20000, 20030 do
		for i, id in Quests.pick(pool, day, open) do
			seen[i][id] = true
		end
	end
	local varied = true
	for i = 1, 3 do
		local n = 0
		for _ in seen[i] do
			n += 1
		end
		if n < 2 then
			varied = false
		end
	end
	check("each tier changes from day to day", varied)
	local crewWhenClosed, crewWhenOpen = false, false
	for day = 20000, 20060 do
		if table.find(Quests.pick(pool, day, closed), "crew2") then
			crewWhenClosed = true
		end
		if table.find(Quests.pick(pool, day, open), "crew2") then
			crewWhenOpen = true
		end
	end
	check("a crew quest is never offered before the crew opens", not crewWhenClosed)
	check("a crew quest is offered on some days once it is open", crewWhenOpen)
end

-- progress counts from the start of the day
local counters = { banks = 40, laps = 7, crew = 3, rares = 12 }
local state = Quests.refresh(nil, 20100, pool, counters, open)
check("a new day starts from the current counters", state.day == 20100 and state.base.banks == 40 and state.base.laps == 7
	and state.base.crew == 3 and state.base.rares == 12)
check("a new day has three quests, none done", #state.ids == 3 and next(state.done) == nil and state.bonus == false)
local bank10 = Quests.find(pool, "bank10") :: Quests.Quest
check("progress counts only today's banks", select(1, Quests.progress(bank10, state, { banks = 44 })) == 4)
check("progress never goes below zero", select(1, Quests.progress(bank10, state, { banks = 30 })) == 0)
local have, need = Quests.progress(bank10, state, { banks = 999 })
check("progress stops at the target", have == 10 and need == 10)
check("the same day keeps the same state", Quests.refresh(state, 20100, pool, { banks = 0, laps = 0, crew = 0, rares = 0 }, closed) == state)

-- finishing pays once; all three pay a bonus once
do
	local s = Quests.refresh(nil, 20100, pool, { banks = 0, laps = 0, crew = 0, rares = 0 }, open)
	local need1 = Quests.find(pool, s.ids[1]) :: Quests.Quest
	local partial = { banks = 0, laps = 0, crew = 0, rares = 0 }
	partial[need1.kind] = need1.n
	local first, bonus1 = Quests.complete(s, pool, partial)
	check("a finished quest is reported", #first == 1 and first[1].id == need1.id and bonus1 == false)
	local again, bonus2 = Quests.complete(s, pool, partial)
	check("a finished quest pays only once", #again == 0 and bonus2 == false)
	local all = { banks = 999, laps = 999, crew = 999, rares = 999 }
	local rest, bonus3 = Quests.complete(s, pool, all)
	check("the other two are reported when done", #rest == 2)
	check("finishing all three pays the bonus", bonus3 == true)
	local _, bonus4 = Quests.complete(s, pool, all)
	check("the bonus pays only once", bonus4 == false)
	local tomorrow = Quests.refresh(s, 20101, pool, all, open)
	check("the next day starts fresh", tomorrow ~= s and next(tomorrow.done) == nil and tomorrow.bonus == false
		and tomorrow.base.banks == 999)
	local fresh = Quests.complete(tomorrow, pool, all)
	check("nothing done before the new day's progress", #fresh == 0)
end

-- the economy: harder pays more, and a whole day stays modest
do
	local minutes = {}
	for _, q in pool do
		minutes[q.tier] = math.max(minutes[q.tier] or 0, q.minutes)
	end
	check("harder tiers pay more minutes", minutes.easy < minutes.medium and minutes.medium < minutes.hard)
	local worst = 0
	for day = 20000, 20060 do
		local total = Config.Quests.bonusMinutes
		for _, id in Quests.pick(pool, day, open) do
			total += (Quests.find(pool, id) :: Quests.Quest).minutes
		end
		worst = math.max(worst, total)
	end
	check("a whole day of quests pays at most 30 minutes of income", worst <= 30, worst)
end

-- the saved state is plain data a DataStore can hold
do
	local s = Quests.refresh(nil, 20200, pool, counters, open)
	local plain = typeof(s.day) == "number" and typeof(s.bonus) == "boolean"
	for i, id in s.ids do
		plain = plain and typeof(i) == "number" and typeof(id) == "string"
	end
	for k, v in s.base do
		plain = plain and typeof(k) == "string" and typeof(v) == "number"
	end
	check("the saved state is plain data", plain)
end

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("quest tests failed")
end
