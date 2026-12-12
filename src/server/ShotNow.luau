--!strict
-- A shooter's shot in progress (brother A 2026-12-12, "Send all five"; GunService, Config.GUNS). No requires, so every
-- service can use it without a require loop.
--
-- Enemy services register how a shot lands on their enemies, reusing their own hit code:
--   ShotNow.Register(name, owns: (Instance) -> Instance?, hit: (player, target, at: Vector3) -> ())
--     owns(part the server's ray hit) returns the target to hand to hit() (their model / weak part), or nil.
-- GunService finds the owner of what its ray hit and calls ShotNow.Run(player, gun, at, fn). While fn runs:
--   ShotNow.Gun(player) -> the Config.GUNS entry (else nil): the hit code skips its melee range + cooldown checks
--     (GunService already checked range, line of sight and the gun's own cooldown);
--   GearService.WeaponOf / Damage use the gun's Power (no combos), CombatFeelService.ShoveDist its Push,
--   HitMarkerService.Contact the real hit point (ShotNow.At).

local ShotNow = {}

type Shot = { player: Player, gun: any, at: Vector3 }
export type Handler = { name: string, owns: (Instance) -> Instance?, hit: (Player, Instance, Vector3) -> () }

local current: Shot? = nil
local handlers: { Handler } = {}

function ShotNow.Register(name: string, owns: (Instance) -> Instance?, hit: (Player, Instance, Vector3) -> ())
	table.insert(handlers, { name = name, owns = owns, hit = hit })
end

-- The handler and target for a part the ray hit (walks up its ancestors), or nil.
function ShotNow.Find(part: Instance): (Handler?, Instance?)
	local inst: Instance? = part
	while inst and inst ~= workspace do
		for _, h in handlers do
			local ok, target = pcall(h.owns, inst)
			if ok and target then
				return h, target
			end
		end
		inst = inst.Parent
	end
	return nil, nil
end

function ShotNow.Run(player: Player, gun: any, at: Vector3, fn: () -> ())
	current = { player = player, gun = gun, at = at }
	local ok, err = pcall(fn)
	current = nil
	if not ok then
		warn("[ShotNow] " .. tostring(err))
	end
end

function ShotNow.Gun(player: Player): any
	local c = current
	return if c and c.player == player then c.gun else nil
end

function ShotNow.At(player: Player): Vector3?
	local c = current
	return if c and c.player == player then c.at else nil
end

return ShotNow
