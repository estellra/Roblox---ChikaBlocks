--!strict
-- Number formatting for the UI.
local Format = {}

-- 1280 -> "1,280"
function Format.withCommas(number: number): string
	local digits = tostring(math.floor(number))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return (string.gsub(grouped, "^,", ""))
end

-- A player's round avatar headshot, as an Image; "" for a bot (the server's bots have negative ids).
function Format.headshot(userId: number?): string
	return if userId and userId > 0 then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150` else ""
end

return Format
