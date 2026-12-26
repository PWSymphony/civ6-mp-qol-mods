-- ===========================================================================
--  MP_QoL_Pack: ChatPanel Lightweight Hook
--  Suppresses internal .mppack_* protocol messages from rendering or playing
--  chat notification sounds while leaving normal player chat untouched.
-- ===========================================================================

local files = {
    "ChatPanel_Expansion2.lua",
    "ChatPanel_Expansion1.lua",
    "ChatPanel.lua",
};

for _, file in ipairs(files) do
    include(file);
    if OnChat then
        print("MPPack ChatFilter: Loaded base " .. file);
        break;
    end
end

local BASE_OnChat            = OnChat;
local BASE_OnMultiplayerChat = OnMultiplayerChat;
local BASE_OnShutdown        = OnShutdown;

local function IsMPPackInternalChat(text)
    return type(text) == "string" and string.sub(string.lower(text), 1, 8) == ".mppack_";
end

function OnChat(fromPlayer, toPlayer, text, eTargetType, playSounds)
    if IsMPPackInternalChat(text) then
        return;
    end
    if BASE_OnChat ~= nil then
        BASE_OnChat(fromPlayer, toPlayer, text, eTargetType, playSounds);
    end
end

function OnMultiplayerChat(fromPlayer, toPlayer, text, eTargetType)
    if IsMPPackInternalChat(text) then
        return;
    end
    if BASE_OnMultiplayerChat ~= nil then
        BASE_OnMultiplayerChat(fromPlayer, toPlayer, text, eTargetType);
    elseif BASE_OnChat ~= nil then
        BASE_OnChat(fromPlayer, toPlayer, text, eTargetType, true);
    end
end

-- Rebind Events.MultiplayerChat so suppression works whether base ChatPanel.lua
-- registered OnMultiplayerChat OR OnChat directly during include().
if BASE_OnMultiplayerChat ~= nil then
    Events.MultiplayerChat.Remove(BASE_OnMultiplayerChat);
    Events.MultiplayerChat.Add(OnMultiplayerChat);
elseif BASE_OnChat ~= nil then
    Events.MultiplayerChat.Remove(BASE_OnChat);
    Events.MultiplayerChat.Add(OnChat);
end

function OnShutdown()
    Events.MultiplayerChat.Remove(OnMultiplayerChat);
    Events.MultiplayerChat.Remove(OnChat);
    if BASE_OnShutdown ~= nil then
        BASE_OnShutdown();
    end
end

ContextPtr:SetShutdown(OnShutdown);
