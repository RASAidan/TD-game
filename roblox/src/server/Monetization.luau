--!strict
--[[
	Monetization.luau — STUB Game Pass and Developer Product hooks.

	Setup (Phase 3 of your handout):
	  1. Creator Dashboard > your experience > Monetization > Passes: create "Lantern VIP" and "Swift Night".
	  2. Monetization > Developer Products: create "Oil Flask" and "Second Gate".
	  3. Paste each numeric id into Config.SHOP (ReplicatedStorage > Lanternfall > Config).

	While an id is 0, "buying" it in Studio grants it for free (and prints a warning),
	so you can test the whole flow before anything exists on the dashboard.

	TODO before launch: record processed PurchaseIds in a DataStore so a product is never
	granted twice after a server crash (Roblox's recommended ProcessReceipt pattern).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Lanternfall"):WaitForChild("Config"))

local Monetization = {}

--- Set by GameSession: grants a product to a player. Return true if granted.
Monetization.onProduct = nil :: ((player: Player, key: string) -> boolean)?
--- Set by GameSession: called when a player gets a pass (bought now or owned on join).
Monetization.onPass = nil :: ((player: Player, key: string) -> ())?

local owned: { [number]: { [string]: boolean } } = {} -- userId -> pass key -> owned
local processed: { [string]: boolean } = {} -- PurchaseId -> true (in-memory only, see TODO)

local function item(key: string): Config.ShopItem?
	for _, it in Config.SHOP do
		if it.key == key then
			return it
		end
	end
	return nil
end

local function itemById(kind: string, id: number): Config.ShopItem?
	for _, it in Config.SHOP do
		if it.kind == kind and it.id == id and id ~= 0 then
			return it
		end
	end
	return nil
end

--- Does this player own the pass (by Config.SHOP key)?
function Monetization.owns(player: Player, key: string): boolean
	local t = owned[player.UserId]
	return t ~= nil and t[key] == true
end

--- Table of owned pass keys for the HUD.
function Monetization.ownedKeys(player: Player): { [string]: boolean }
	return owned[player.UserId] or {}
end

local function setOwned(player: Player, key: string)
	owned[player.UserId] = owned[player.UserId] or {}
	if owned[player.UserId][key] then
		return
	end
	owned[player.UserId][key] = true
	if Monetization.onPass then
		Monetization.onPass(player, key)
	end
end

--- Call when a player joins: checks which passes they already own.
function Monetization.loadPlayer(player: Player)
	owned[player.UserId] = owned[player.UserId] or {}
	for _, it in Config.SHOP do
		if it.kind == "pass" and it.id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, it.id)
			if ok and has then
				setOwned(player, it.key)
			elseif not ok then
				warn(`[Lanternfall] Could not check pass {it.key}: {has}`)
			end
		end
	end
end

function Monetization.unloadPlayer(player: Player)
	owned[player.UserId] = nil
end

--- Shows the Roblox purchase prompt (or fakes the purchase in Studio for id-0 items).
function Monetization.prompt(player: Player, key: string)
	local it = item(key)
	if not it then
		return
	end
	if it.id == 0 then
		if RunService:IsStudio() then
			warn(`[Lanternfall] STUB purchase of "{it.name}" (id 0) granted for testing. Set its id in Config.SHOP.`)
			if it.kind == "pass" then
				setOwned(player, it.key)
			elseif Monetization.onProduct then
				Monetization.onProduct(player, it.key)
			end
		end
		return
	end
	if it.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, it.id)
	else
		MarketplaceService:PromptProductPurchase(player, it.id)
	end
end

function Monetization.init()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local it = itemById("pass", passId)
		if purchased and it then
			setOwned(player, it.key)
		end
	end)

	-- Developer Products: Roblox calls this until we return PurchaseGranted.
	MarketplaceService.ProcessReceipt = function(receipt)
		if processed[receipt.PurchaseId] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local it = itemById("product", receipt.ProductId)
		if not player or not it or not Monetization.onProduct then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, granted = pcall(Monetization.onProduct, player, it.key)
		if ok and granted then
			processed[receipt.PurchaseId] = true
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return Monetization
