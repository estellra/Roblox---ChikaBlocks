--!strict
-- The memory screen's light (PHASE10): the ember where the pointer is, and the glow it leaves behind, fading over
-- FADE seconds. Plain numbers in pixels and seconds, so the Lune tests can run it.

export type Point = { x: number, y: number, born: number }
export type Trail = { points: { Point } }

local MemoryLight = {}

MemoryLight.FADE = 2.5 -- seconds a lit spot takes to go dark again
MemoryLight.TRAIL_REACH = 0.85 -- a trail spot's light reaches this share of the ember's radius
MemoryLight.TRAIL_STRENGTH = 0.8 -- and is at most this bright
MemoryLight.SPACING = 0.3 -- in radii: how far the ember moves before it leaves another spot

function MemoryLight.new(): Trail
	return { points = {} }
end

-- 1 in the middle of a light, easing to 0 at `d` = 1 (its radius).
function MemoryLight.falloff(d: number): number
	if d >= 1 then
		return 0
	end
	local t = 1 - d * d
	return t * t
end

-- Leaves a spot where the ember is once it has moved far enough from the last one, and forgets the dark ones.
function MemoryLight.step(trail: Trail, x: number, y: number, radius: number, now: number)
	local points = trail.points
	for index = #points, 1, -1 do
		if now - points[index].born >= MemoryLight.FADE then
			table.remove(points, index)
		end
	end
	local last = points[#points]
	local spacing = radius * MemoryLight.SPACING
	if not last or (last.x - x) ^ 2 + (last.y - y) ^ 2 >= spacing * spacing then
		table.insert(points, { x = x, y = y, born = now })
	end
end

-- How bright a trail spot still is, 0..1.
function MemoryLight.fade(point: Point, now: number): number
	local left = 1 - (now - point.born) / MemoryLight.FADE
	return if left <= 0 then 0 else MemoryLight.TRAIL_STRENGTH * left ^ 1.5
end

-- How lit (x, y) is, 0..1: the ember at (lx, ly) with `radius`, or the brightest trail spot.
function MemoryLight.at(trail: Trail, lx: number, ly: number, radius: number, now: number, x: number, y: number): number
	local best = MemoryLight.falloff(math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2) / radius)
	local reach = radius * MemoryLight.TRAIL_REACH
	for _, point in trail.points do
		local strength = MemoryLight.fade(point, now)
		if strength > best then
			best =
				math.max(best, strength * MemoryLight.falloff(math.sqrt((x - point.x) ^ 2 + (y - point.y) ^ 2) / reach))
		end
	end
	return best
end

return MemoryLight
