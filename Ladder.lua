-- What Pretty Fast may lower, and in what order.
-- Each step is { level, pain, gain }:
--   level = the value the setting drops to
--   pain  = how noticeable the drop is (lowest goes first, highest comes back first)
--   gain  = first guess at the FPS gained (0.03 = 3%); real measurements replace it as you play
local _, ns = ...

-- How far down each look may go.
ns.LOOKS = {
	{ key = "beauty", name = "Beauty", limit = 12, tip = "Only trims things you will hardly notice." },
	{ key = "balanced", name = "Balanced", limit = 26, tip = "Trims a little more when a fight or city really needs it." },
	{ key = "fps", name = "FPS first", limit = 50, tip = "Does whatever it takes to reach your target." },
	{ key = "turbo", name = "Turbo", limit = 99, tip = "For older computers and laptops. Goes lower than everything else, down to half the sharpness, and still gives back whatever your computer can carry." },
}

-- Steps with more pain than 50 are for Turbo only.
ns.TURBO = 50

-- Left alone on purpose:
--   texture resolution and filtering: changing them freezes the game while textures reload
--   projected textures and outlines: they show ground effects and targets you need to see
ns.LADDER = {
	-- Stays at the top: the grass settings further down do the fine work.
	{ key = "GroundClutter", name = "Ground clutter", max = 9, steps = {} },
	{ key = "ShadowQuality", name = "Shadows", max = 5, steps = {
		{ 4, 2, .03 }, { 3, 4, .05 }, { 2, 10, .06 }, { 1, 22, .06 }, { 0, 40, .05 } } },
	{ key = "SSAO", name = "Ambient occlusion", max = 4, steps = {
		{ 3, 2, .025 }, { 2, 7, .025 }, { 1, 16, .025 }, { 0, 28, .03 } } },
	{ key = "LiquidDetail", name = "Water", max = 3, steps = {
		{ 2, 3, .01 }, { 1, 14, .02 }, { 0, 52, .02 } } },
	{ key = "ParticleDensity", name = "Particles", max = 5, steps = {
		{ 4, 3, .01 }, { 3, 8, .02 }, { 2, 18, .03 }, { 1, 32, .03 } } },
	{ key = "ComputeEffects", name = "Compute effects", max = 4, steps = {
		{ 3, 4, .02 }, { 2, 9, .02 }, { 1, 17, .02 }, { 0, 30, .02 } } },
	{ key = "ViewDistance", name = "View distance", max = 9, steps = {
		{ 8, 4, .03 }, { 7, 6, .03 }, { 6, 11, .03 }, { 5, 16, .03 }, { 4, 24, .03 }, { 3, 33, .03 }, { 2, 44, .03 }, { 1, 56, .03 }, { 0, 66, .03 } } },
	{ key = "EnvironmentDetail", name = "Environment detail", max = 9, steps = {
		{ 8, 3, .02 }, { 7, 5, .02 }, { 6, 10, .02 }, { 5, 15, .02 }, { 4, 23, .02 }, { 3, 34, .02 }, { 2, 45, .02 }, { 1, 57, .03 }, { 0, 67, .03 } } },
	{ key = "DepthEffects", name = "Depth effects", max = 3, steps = {
		{ 2, 5, .01 }, { 1, 15, .01 }, { 0, 51, .01 } } },
	{ key = "LightMode", name = "Lighting", max = 3, steps = {
		{ 2, 5, .025 }, { 1, 13, .025 }, { 0, 26, .025 } } },
	{ key = "SpellDensity", name = "Other players' spells", max = 2, steps = {
		{ 1, 20, .03 }, { 0, 35, .03 } } },
	-- The levels here are a share of the ceiling.
	{ key = "RenderScale", name = "Render scale", max = 1, scale = true, steps = {
		{ .95, 6, .05 }, { .90, 9, .05 }, { .85, 14, .05 }, { .80, 20, .05 }, { .75, 25, .05 }, { .70, 34, .05 }, { .65, 42, .05 }, { .60, 48, .05 }, { .55, 60, .05 }, { .50, 72, .05 } } },

	-- Detail beyond the game's own sliders ("extra"). Moving a slider makes the game overwrite these,
	-- so the engine writes them again afterwards.
	--   top   = levels to try, best first, for when the game refuses one
	--   less  = lower numbers mean more detail
	-- The tops are a step beyond Ultra, not the engine's limits: those can cost four fifths of the FPS in a city.
	{ key = "groundEffectDensity", name = "Grass thickness", extra = true, top = { 96, 64 }, steps = {
		{ 64, 1, .02 }, { 48, 5, .02 }, { 32, 13, .02 }, { 16, 26, .02 }, { 8, 51, .01 } } },
	{ key = "groundEffectDist", name = "Grass distance", extra = true, top = { 320, 200 }, steps = {
		{ 260, 1, .02 }, { 200, 4, .02 }, { 130, 10, .02 }, { 70, 19, .02 }, { 40, 51, .01 } } },
	{ key = "groundEffectFade", name = "Grass fade", extra = true, top = { 330, 210 }, steps = {
		{ 270, 1, .005 }, { 210, 4, .005 }, { 140, 10, .005 }, { 80, 19, .005 } } },
	{ key = "lodObjectCullSize", name = "Small objects", extra = true, less = true, top = { 12, 15 }, steps = {
		{ 15, 2, .03 }, { 18, 8, .03 }, { 24, 21, .03 }, { 30, 36, .03 }, { 45, 55, .03 } } },
	{ key = "lodObjectFadeScale", name = "Object distance", extra = true, top = { 150, 125 }, steps = {
		{ 125, 2, .02 }, { 100, 8, .02 }, { 75, 28, .03 }, { 50, 54, .03 } } },
	{ key = "doodadLodScale", name = "Prop detail", extra = true, top = { 150, 125 }, steps = {
		{ 125, 2, .02 }, { 100, 7, .02 }, { 75, 28, .02 }, { 50, 54, .02 } } },
	{ key = "terrainLodDist", name = "Hill detail", extra = true, top = { 700, 600 }, steps = {
		{ 550, 2, .01 }, { 400, 9, .02 }, { 250, 53, .02 } } },
	{ key = "wmoLodDist", name = "Building detail", extra = true, top = { 500, 400 }, steps = {
		{ 400, 2, .02 }, { 300, 9, .02 }, { 200, 53, .02 } } },
	{ key = "horizonStart", name = "Horizon distance", extra = true, top = { 4000, 2500 }, steps = {
		{ 2500, 2, .02 }, { 1600, 5, .02 }, { 800, 12, .01 }, { 400, 53, .01 } } },
	{ key = "shadowSoft", name = "Soft shadows", extra = true, top = { 1 }, steps = { { 0, 3, .11 } } },
	{ key = "sunShafts", name = "Sun rays", extra = true, top = { 2 }, steps = { { 1, 6, .01 }, { 0, 17, .01 } } },
	{ key = "reflectionMode", name = "Reflections", extra = true, top = { 3 }, steps = { { 2, 8, .02 }, { 1, 20, .02 }, { 0, 52, .02 } } },
	{ key = "rippleDetail", name = "Water ripples", extra = true, top = { 3, 2 }, steps = { { 1, 11, .01 }, { 0, 51, .01 } } },
	{ key = "weatherDensity", name = "Weather", extra = true, top = { 3, 2 }, steps = { { 1, 14, .01 }, { 0, 52, .01 } } },
}
for _, s in ipairs(ns.LADDER) do
	-- Inside the addon "bigger is prettier" always holds, so the backwards ones are flipped.
	if s.less then
		for i, v in ipairs(s.top) do s.top[i] = -v end
		for _, step in ipairs(s.steps) do step[1] = -step[1] end
	end
	if s.top then s.max = s.top[1] end
end

-- Hidden settings the game may rewrite when a slider moves. Never changed on purpose, only backed up and put back,
-- so console tweaks made by hand survive.
ns.KEEP = {}
for name in ("clusteredShading entityLodDist entityShadowFadeScale farclip horizonClip lodObjectCullDist lodObjectMinSize "
	.. "OutlineEngineMode particleDensity particleMTDensity ParticulatesEnabled pbrLiquidDetail projectedTextures refraction "
	.. "shadowBlendCascades shadowMode shadowNumCascades shadowRt shadowTextureSize spellClutter SSAO TerrainLodDiv "
	.. "terrainMipLevel volumeFog volumeFogLevel WaterDetail giQuality DepthBasedOpacity"):gmatch("%S+") do
	ns.KEEP[#ns.KEEP + 1] = name
end

-- The speed test tries these one after another, most beauty for the money first.
ns.GROUPS = {
	{ "sharpness", "RenderScale" }, { "ambient occlusion", "SSAO" }, { "lighting", "LightMode" }, { "effects", "ComputeEffects", "DepthEffects", "sunShafts" },
	{ "water", "LiquidDetail", "rippleDetail", "reflectionMode" }, { "shadows", "ShadowQuality" }, { "view distance", "ViewDistance" },
	{ "scenery", "EnvironmentDetail" }, { "spells", "ParticleDensity", "SpellDensity", "weatherDensity" },
	{ "grass", "groundEffectDensity", "groundEffectDist", "groundEffectFade" }, { "soft shadows", "shadowSoft" },
	{ "small objects", "lodObjectCullSize", "lodObjectFadeScale", "doodadLodScale" }, { "far scenery", "terrainLodDist", "wmoLodDist", "horizonStart" },
}
