--!strict
-- A module in the shape every shared module in plugin/ takes: a factory
-- given `tern`, returning the module. host.luau writes
-- `require("./x")(tern)`, a test `require("../plugin/x")(stub(...))`.
return function(tern)
	local WINDOWS = tern.runtime.os == "windows"

	local M = {}

	function M.home(): string?
		return tern.getenv(if WINDOWS then "USERPROFILE" else "HOME")
	end

	return M
end
