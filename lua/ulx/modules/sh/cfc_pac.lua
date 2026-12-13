local CATEGORY_NAME = "Utility"
local PUNISHMENT = "pacban"

CFCUlxCommands.pac = CFCUlxCommands.pac or {}
local cmd = CFCUlxCommands.pac

function cmd.clearPac( callingPlayer, targetPlayers )
    if not pace then
        callingPlayer:PrintMessage( HUD_PRINTTALK, "Pac is not installed on the server!" )
        return
    end

    for _, ply in ipairs( targetPlayers ) do
        pace.ClearOutfit( ply )
        if pac and pac.emut then
            pac.emut.RemoveMutationsForPlayer( ply )
        end
    end

    ulx.fancyLogAdmin( callingPlayer, "#A cleared #T's pac", targetPlayers )
end

local clearpacCommand = ulx.command( CATEGORY_NAME, "ulx clearpac", cmd.clearPac, "!clearpac" )
clearpacCommand:addParam{ type = ULib.cmds.PlayersArg }
clearpacCommand:defaultAccess( ULib.ACCESS_ADMIN )
clearpacCommand:help( "Clear the pac for the target(s)." )

if SERVER then
    local function enable( ply )
        ply.cfcPacBanned = true

        if pace and pace.ClearOutfit then
            pace.ClearOutfit( ply )
        end

        if pac and pac.emut then
            pac.emut.RemoveMutationsForPlayer( ply )
        end
    end

    local function disable( ply )
        ply.cfcPacBanned = false
    end

    TimedPunishments.Register( PUNISHMENT, enable, disable )

    local function checkRestriction( ply )
        if not IsValid( ply ) or not ply:IsPlayer() then return end

        -- PAC can arrive before PlayerFullLoad restores timed punishments
        if ply.cfcPacBanned == nil then
            local punishments = TimedPunishments.Data:getActivePunishments( ply:SteamID64() )
            ply.cfcPacBanned = punishments and punishments[PUNISHMENT] ~= nil or false
        end

        if ply.cfcPacBanned then
            return false, "You are restricted from wearing PAC outfits."
        end
    end

    hook.Add( "pac_CanWearParts", "CFC_ULXCommands_PACRestriction", function( ply )
        local allowed, reason = checkRestriction( ply )
        if allowed ~= false then return end

        -- One outfit can submit several parts, so avoid repeating the alert for each part
        local now = CurTime()
        if now >= ( ply.cfcPacBanNextAlert or 0 ) then
            ply.cfcPacBanNextAlert = now + 3
            ply:ChatPrint( "[PAC] " .. reason )
        end

        return false, reason
    end )
    hook.Add( "PACMutateEntity", "CFC_ULXCommands_PACRestriction", checkRestriction )
    hook.Add( "PrePACConfigApply", "CFC_ULXCommands_PACRestriction", function( ply, data )
        -- Allow removal messages, including ClearOutfit, while restricted
        if not istable( data.part ) then return end

        return checkRestriction( ply )
    end )
end

TimedPunishments.MakeULXCommands(
    PUNISHMENT,
    "restricted ## from wearing PAC outfits",
    "removed ##'s PAC restriction",
    CATEGORY_NAME,
    "Restrict PAC usage for a number of minutes (0 for permanent)."
)
