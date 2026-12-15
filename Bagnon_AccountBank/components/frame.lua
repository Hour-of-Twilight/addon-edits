--[[
	frame.lua
		A Bagnon frame for the account bank: tabs where the bag buttons go, currencies where the money goes
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local Frame = Bagnon.Classy:New('Frame', Bagnon.Frame)
Frame:Hide()
Bagnon.AccountFrame = Frame

function Frame:OnShow() -- HoT's window plays the open and close sounds
	self:UpdateEvents()
	self:UpdateLook()
end

function Frame:OnHide()
	-- HoT's window closes the account bank, and the banker unless its bank window is up
	if AccountBankFrame:IsShown() then
		AccountBankFrame:Hide()
	end
	self:UpdateEvents()

	--fix issue where a frame is hidden, but not via bagnon controlled methods (ie, close on escape)
	if self:IsFrameShown() then
		self:HideFrame()
	end
end

function Frame:CreateItemFrame()
	local f = Bagnon.AccountItemFrame:New(self:GetFrameID(), self)
	self.itemFrame = f
	return f
end

function Frame:CreateBagFrame()
	local f = Bagnon.AccountTabFrame:New(self:GetFrameID(), self)
	self.bagFrame = f
	return f
end

function Frame:CreateMoneyFrame()
	local f = Bagnon.AccountCurrencyFrame:New(self:GetFrameID(), self)
	self.moneyFrame = f
	return f
end

function Frame:HasBagFrame()
	return true
end

function Frame:IsBagFrameShown()
	return true
end

function Frame:HasBagToggle()
	return false
end

function Frame:HasPlayerSelector()
	return false
end

function Frame:HasMoneyFrame()
	return true
end

function Frame:CreateTitleFrame()
	local f = self.super.CreateTitleFrame(self)
	f.GetTitleText = function() return ACCOUNT_BANK_TITLE or 'Account Bank' end
	f:UpdateText()
	return f
end
