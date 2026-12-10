--!strict
-- What is under a tap or click: the nearest usable ProximityPrompt on the thing you touched (brother A 2026-12-10:
-- "look at games and how they grab/carry and drop, way less E to interact"). Used by TapToUse.client (tap an
-- object = use it) and by tools that also use the mouse button (the net) so a click on a thing doesn't throw too.
local Players = game:GetService("Players")

local TapTarget = {}

local player = Players.LocalPlayer

-- The prompt the thing at this screen point offers, if you are close enough to use it.
function TapTarget.PromptAt(screen: Vector2): ProximityPrompt?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if not root or not camera then
		return nil
	end
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char :: Instance }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 120, params)
	if not hit then
		return nil
	end
	-- Look on the part, then up through its models (a prompt sits on the model's main part or the NPC's root).
	local node: Instance? = hit.Instance
	local depth = 0
	while node and node ~= workspace and depth < 6 do
		for _, d in (if node:IsA("Model") then node:GetDescendants() else node:GetChildren()) do
			if d:IsA("ProximityPrompt") and d.Enabled then
				local holder = d.Parent
				local at = if holder and holder:IsA("BasePart") then holder.Position
					elseif holder and holder:IsA("Attachment") then holder.WorldPosition
					elseif holder and holder:IsA("Model") then holder:GetPivot().Position
					else nil
				if at and (at - root.Position).Magnitude <= d.MaxActivationDistance + 2 then
					return d
				end
			end
		end
		node = node.Parent
		depth += 1
	end
	return nil
end

return TapTarget
