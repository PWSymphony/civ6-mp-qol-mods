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

local BASE_OnChat = OnChat;

function OnChat(fromPlayer, toPlayer, text, eTargetType, playSounds)
    if type(text) == "string" and string.sub(string.lower(text), 1, 8) == ".mppack_" then
        return;
    end
    if BASE_OnChat ~= nil then
        BASE_OnChat(fromPlayer, toPlayer, text, eTargetType, playSounds);
    end
end
