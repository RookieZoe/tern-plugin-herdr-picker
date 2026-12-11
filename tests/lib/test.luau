--!strict
-- A small test library for the luau CLI. Each test file is its own luau
-- process: it calls `test` for each case and `done` at the end, which raises
-- when a case failed, so `luau` exits non-zero.
--
--   local t = require("./lib/test")
--   t.test("name", function() t.eq(actual, expected) end)
--   t.done()

local T = {}

local passed, failed = 0, 0

local function show(v: any): string
	if type(v) == "string" then
		return string.format("%q", v)
	elseif type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, "[" .. show(k) .. "] = " .. show(v[k]))
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local function same(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- Runs one case; an error inside `fn` fails it and the file goes on.
function T.test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		failed += 1
		print("FAIL  " .. name .. "\n      " .. tostring(err))
	end
end

-- Deep equality on tables, `==` on everything else.
function T.eq(actual: any, expected: any, what: string?)
	if not same(actual, expected) then
		error((what and what .. ": " or "") .. "expected " .. show(expected) .. ", got " .. show(actual), 2)
	end
end

-- Expects `fn` to raise; returns the message.
function T.raises(fn: () -> ()): string
	local ok, err = pcall(fn)
	if ok then
		error("expected an error, none was raised", 2)
	end
	return tostring(err)
end

-- Ends the file: prints the count and raises if any case failed.
function T.done()
	print(string.format("%d passed, %d failed", passed, failed))
	if failed > 0 then
		error(failed .. " failed", 0)
	end
end

return T
