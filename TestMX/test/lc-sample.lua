-- jeti-lc check: run-tests.sh compiles this with jeti-lc (stripped and -g)
-- and compares the bytes with lc-sample.lc and lc-sample-g.lc, made by
-- JETI's luac (luac -s / luac, run in this folder). Don't change it
-- without remaking those two files.
-- Coded by Claude Code with guidance from D. McQueeney
local short = "a short string"
local long = string.rep("x", 10) .. "a string constant longer than 255 bytes, so its size is written after an 0xFF byte: " ..
   "0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789" ..
   "0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789"
local ints = {0, 1, -1, 255, 65535, 2147483647, -2147483648}
local floats = {0.5, -1.25, 3.14159, 1e10, 1/3}
local count = 0
local function counter(step)
   return function() count = count + step; return count end
end
local t = {name = "sample", [1] = true, [2] = false, nested = {a = {b = {c = "deep"}}}}
local up = counter(2)
local s = 0
for i = 1, #ints do s = s + ints[i] % 7 end
for _, f in ipairs(floats) do s = s + f end
return {short = short, long = long, t = t, up = up, sum = s, len = #long}
