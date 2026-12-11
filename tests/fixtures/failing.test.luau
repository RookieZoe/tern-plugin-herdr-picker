--!strict
-- Fails on purpose, for runner.test.sh; tests/run.sh's default run skips
-- tests/fixtures/.
local t = require("../lib/test")

t.test("a case that fails", function()
	t.eq(1, 2)
end)

t.done()
