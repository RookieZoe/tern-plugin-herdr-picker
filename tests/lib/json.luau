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
					local code = tonumber(string.sub(text, pos + 2, pos + 5), 16) or fail("bad \\u escape")
					pos += 6
					if code >= 0xD800 and code <= 0xDBFF and string.sub(text, pos, pos + 1) == "\\u" then
						local low = tonumber(string.sub(text, pos + 2, pos + 5), 16) or fail("bad \\u escape")
						code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
						pos += 6
					end
					table.insert(out, utf8.char(code))
				else
					table.insert(out, ESCAPES[e] or fail("bad escape"))
					pos += 2
				end
			else
				local stop = string.find(text, '["\\]', pos) or #text + 1
				table.insert(out, string.sub(text, pos, stop - 1))
				pos = stop
			end
		end
	end

	local function num(): number
		local s, e = string.find(text, "^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
		if not s then
			fail("unexpected character")
		end
		local n = tonumber(string.sub(text, s :: number, e)) or fail("bad number")
		pos = (e :: number) + 1
		return n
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
		return if value == math.floor(value) and math.abs(value) < 2 ^ 53
			then string.format("%d", value)
			else string.format("%.17g", value)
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
	local members = {}
	for k, v in value do
		table.insert(members, { tostring(k), v })
	end
	table.sort(members, function(a, b)
		return a[1] < b[1]
	end)
	for _, m in members do
		table.insert(parts, quote(m[1]) .. ":" .. J.encode(m[2]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

return J
