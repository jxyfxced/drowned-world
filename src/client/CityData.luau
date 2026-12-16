--!strict
-- CityData: what CityView drew, for the maps (MapDraw). CityView fills it after each build; Minimap redraws when
-- `Changed` fires. Rects are in town grid studs: e = east, n = north of the town centre, w along east, h along north.

export type Rect = { e: number, n: number, w: number, h: number, kind: string, color: Color3?, rot: number? }

local changed = Instance.new("BindableEvent")

local CityData = {
	town = nil :: Vector3?,
	rects = {} :: { Rect },
	version = 0,
	Changed = changed.Event,
}

function CityData.Set(town: Vector3, rects: { Rect })
	CityData.town = town
	CityData.rects = rects
	CityData.version += 1
	changed:Fire()
end

return CityData
