--!strict
-- JSON for the tern stub, behaving as tern.d.luau describes `tern.json`:
-- decoded arrays come back array-tagged, null object members are dropped,
-- null array items are `null`; encode writes tables with keys 1..n (or tagged
-- by `array`) as arrays and sorts object keys, so output is stable in tests.

local J = {}

local tagged: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

J.null = setmetatable({}, {
	__tostring = function()
		return "json.null"
	end,
})

function J.array(t: { any }?): { any }
	local a = t or {}
	tagged[a] = true
	return a
end

-- decode ---------------------------------------------------------------------

local ESCAPES = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

function J.decode(text: string): any
	local pos = 1

	local function fail(what: string): never
		error(string.format("json.decode: %s at byte %d", what, pos), 0)
	end

	local function skip()
		pos = string.find(text, "[^ \t\r\n]", pos) or #text + 1
	end

	local value: () -> any

	local function hex4(at: number): number
		local digits = string.sub(text, at, at + 3)
		if not string.find(digits, "^%x%x%x%x$") then
			fail("bad \\u escape")
		end
		return tonumber(digits, 16) :: number
	end

	local function str(): string
		pos += 1 -- opening quote
		local out = {}
		while true do
			local c = string.sub(text, pos, pos)
			if c == "" then
				fail("unterminated string")
			elseif c == '"' then
				pos += 1
				return table.concat(out)
			elseif c == "\\" then
				local e = string.sub(text, pos + 1, pos + 1)
				if e == "u" then
					local code = hex4(pos + 2)
					pos += 6
					if code >= 0xD800 and code <= 0xDBFF then
						local low = if string.sub(text, pos, pos + 1) == "\\u" then hex4(pos + 2) else -1
						if low < 0xDC00 or low > 0xDFFF then
							fail("lone high surrogate")
						end
						code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
						pos += 6
					elseif code >= 0xDC00 and code <= 0xDFFF then
						fail("lone low surrogate")
					end
					table.insert(out, utf8.char(code))
				else
					local ch = ESCAPES[e]
					if ch == nil then
						fail("bad escape")
					end
					table.insert(out, ch)
					pos += 2
				end
			elseif string.byte(c) < 0x20 then
				fail("control character in string")
			else
				local stop = string.find(text, '[%c"\\]', pos) or #text + 1
				table.insert(out, string.sub(text, pos, stop - 1))
				pos = stop
			end
		end
	end

	-- JSON's grammar: -?(0|[1-9]digits)(.digits)?([eE][-+]?digits)?
	local function num(): number
		local start = pos
		local function digits(what: string)
			local _, e = string.find(text, "^%d+", pos)
			if e == nil then
				fail(what)
			end
			pos = (e :: number) + 1
		end
		if string.sub(text, pos, pos) == "-" then
			pos += 1
		end
		if string.sub(text, pos, pos) == "0" then
			pos += 1
		elseif string.find(text, "^[1-9]", pos) then
			digits("bad number")
		else
			fail("unexpected character")
		end
		if string.sub(text, pos, pos) == "." then
			pos += 1
			digits("digits expected after .")
		end
		if string.find(text, "^[eE]", pos) then
			pos += 1
			if string.find(text, "^[-+]", pos) then
				pos += 1
			end
			digits("digits expected in exponent")
		end
		return tonumber(string.sub(text, start, pos - 1)) :: number
	end

	local function literal(word: string, v: any): any
		if string.sub(text, pos, pos + #word - 1) ~= word then
			fail("unexpected character")
		end
		pos += #word
		return v
	end

	local function arr(): { any }
		pos += 1
		local out = J.array({})
		skip()
		if string.sub(text, pos, pos) == "]" then
			pos += 1
			return out
		end
		while true do
			local v = value()
			table.insert(out, if v == nil then J.null else v)
			skip()
			local c = string.sub(text, pos, pos)
			pos += 1
			if c == "]" then
				return out
			elseif c ~= "," then
				fail("expected , or ]")
			end
		end
	end

	local function obj(): { [string]: any }
		pos += 1
		local out = {}
		skip()
		if string.sub(text, pos, pos) == "}" then
			pos += 1
			return out
		end
		while true do
			skip()
			if string.sub(text, pos, pos) ~= '"' then
				fail("expected a member name")
			end
			local k = str()
			skip()
			if string.sub(text, pos, pos) ~= ":" then
				fail("expected :")
			end
			pos += 1
			out[k] = value() -- null (nil) drops the member
			skip()
			local c = string.sub(text, pos, pos)
			pos += 1
			if c == "}" then
				return out
			elseif c ~= "," then
				fail("expected , or }")
			end
		end
	end

	function value(): any
		skip()
		local c = string.sub(text, pos, pos)
		if c == "{" then
			return obj()
		elseif c == "[" then
			return arr()
		elseif c == '"' then
			return str()
		elseif c == "t" then
			return literal("true", true)
		elseif c == "f" then
			return literal("false", false)
		elseif c == "n" then
			return literal("null", nil)
		elseif c == "" then
			fail("unexpected end")
		end
		return num()
	end

	local v = value()
	skip()
	if pos <= #text then
		fail("trailing text")
	end
	return if v == nil then J.null else v
end

-- encode ---------------------------------------------------------------------

local function quote(s: string): string
	return '"'
		.. string.gsub(s, '[%c"\\]', function(c: string): string
			local named = ({ ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" })[c]
			return named or string.format("\\u%04x", string.byte(c))
		end)
		.. '"'
end

local function is_array(t: { [any]: any }): boolean
	if tagged[t] then
		return true
	end
	local n = 0
	for _ in t do
		n += 1
	end
	return n > 0 and n == #t
end

-- `pretty` is accepted and ignored: tests compare compact output.
function J.encode(value: any, pretty: boolean?): string
	if value == nil or value == J.null then
		return "null"
	end
	local kind = type(value)
	if kind == "string" then
		return quote(value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			error("json.encode: " .. tostring(value) .. " has no JSON form", 2)
		end
		if value == math.floor(value) and math.abs(value) < 2 ^ 53 then
			return string.format("%d", value)
		end
		for precision = 15, 16 do -- the shortest that reads back the same
			local s = string.format("%." .. precision .. "g", value)
			if tonumber(s) == value then
				return s
			end
		end
		return string.format("%.17g", value)
	elseif kind ~= "table" then
		error("json.encode: can't encode a " .. kind, 2)
	end
	local parts = {}
	if is_array(value) then
		for _, v in ipairs(value) do
			table.insert(parts, J.encode(v))
		end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local members: { { name: string, value: any } } = {}
	for k, v in value do
		table.insert(members, { name = tostring(k), value = v })
	end
	table.sort(members, function(a: { name: string, value: any }, b: { name: string, value: any }): boolean
		return a.name < b.name
	end)
	for _, m in members do
		table.insert(parts, quote(m.name) .. ":" .. J.encode(m.value))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

return J
