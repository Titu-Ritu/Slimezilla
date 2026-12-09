--[[
	Client entry point. Loads every controller, then Init (wire-up) and Start (run).
	Controllers receive the table of all controllers in Init so they can talk
	to each other without circular requires.
]]

local Controllers = script.Parent:WaitForChild("Controllers")

local ORDER = {
	"EffectsController",
	"LightingController",
	"CameraController",
	"SlimeVisualController",
	"ObjectController",
	"LabController",
	"UIController",
	"PadPickerController",
	"WorldPickerController",
	"SizeMeterController",
	"ShopController",
	"PopupController",
	"AttentionController",
	"GuardianController",
	"DrainController",
	"HideController",
	"FeelController",
	"RunawayVisualController",
	"TreasureController",
	"HeavySlurpController",
	"HazardController",
	"TrainingController",
	"PvPController",
	"BookController",
	"RebirthController",
	"EventController",
	"StoreController",
	"SettingsController",
}

local loaded = {}
for _, name in ORDER do
	loaded[name] = require(Controllers:WaitForChild(name))
end
for _, name in ORDER do
	local c = loaded[name]
	if c.Init then
		c.Init(loaded)
	end
end
for _, name in ORDER do
	local c = loaded[name]
	if c.Start then
		task.spawn(c.Start)
	end
end
