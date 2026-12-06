local CATEGORY_NAME = "Utility"
local PUNISHMENT = "timepacban"
local BLOCK_MESSAGE = "CFC_ULXCommands_BlockPAC"
local IGNORE_ID = "CFC_ULXCommands_PersonalBlock"

CFCUlxCommands.pac = CFCUlxCommands.pac or {}
local cmd = CFCUlxCommands.pac

function cmd.clearPac( callingPlayer, targetPlayers )
    if not pace then
        callingPlayer:PrintMessage( HUD_PRINTTALK, "Pac is not installed on the server!" )
        return
    end

    for _, ply in ipairs( targetPlayers ) do
        pace.ClearOutfit( ply )
        pac.emut.RemoveMutationsForPlayer( ply )
    end

    ulx.fancyLogAdmin( callingPlayer, "#A cleared #T's pac", targetPlayers )
end

local clearpacCommand = ulx.command( CATEGORY_NAME, "ulx clearpac", cmd.clearPac, "!clearpac" )
clearpacCommand:addParam{ type = ULib.cmds.PlayersArg }
clearpacCommand:defaultAccess( ULib.ACCESS_ADMIN )
clearpacCommand:help( "Clear the pac for the target(s)." )

if SERVER then
    util.AddNetworkString( BLOCK_MESSAGE )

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

        -- PAC can arrive before PlayerFullLoad restores timed punishments.
        if ply.cfcPacBanned == nil then
            local punishments = TimedPunishments.Data:getActivePunishments( ply:SteamID64() )
            if not punishments then return false, "Unable to load PAC restrictions." end

            ply.cfcPacBanned = punishments[PUNISHMENT] ~= nil
        end

        if ply.cfcPacBanned then
            return false, "You are restricted from wearing PAC outfits."
        end
    end

    hook.Add( "pac_CanWearParts", "CFC_ULXCommands_PACRestriction", checkRestriction )
    hook.Add( "PACMutateEntity", "CFC_ULXCommands_PACRestriction", checkRestriction )
    hook.Add( "PrePACConfigApply", "CFC_ULXCommands_PACRestriction", function( ply, data )
        -- Allow removal messages, including ClearOutfit, while restricted.
        if not istable( data.part ) then return end

        return checkRestriction( ply )
    end )
else
    net.Receive( BLOCK_MESSAGE, function()
        local target = net.ReadEntity()
        local blocked = net.ReadBool()
        if not IsValid( target ) then return end

        if not pac or not pac.ToggleIgnoreEntity then
            chat.AddText( "PAC3 is not available on your client." )
            return
        end

        pac.ToggleIgnoreEntity( target, blocked, IGNORE_ID )
        chat.AddText( ( blocked and "Blocked " or "Unblocked " ) .. target:Nick() .. "'s PAC on your client." )
    end )
end

function cmd.block( callingPly, targetPly, shouldUndo )
    if not IsValid( callingPly ) then
        ULib.tsayError( callingPly, "Personal PAC blocks must be used by a player.", true )
        return
    end

    if callingPly == targetPly then
        ULib.tsayError( callingPly, "You cannot block your own PAC.", true )
        return
    end

    net.Start( BLOCK_MESSAGE )
    net.WriteEntity( targetPly )
    net.WriteBool( not shouldUndo )
    net.Send( callingPly )
end

local block = ulx.command( CATEGORY_NAME, "ulx blockpac", cmd.block, "!blockpac" )
block:addParam{ type = ULib.cmds.PlayerArg, ULib.cmds.ignoreCanTarget }
block:addParam{ type = ULib.cmds.BoolArg, invisible = true }
block:defaultAccess( ULib.ACCESS_ALL )
block:help( "Hide a player's PAC only on your client until they disconnect." )
block:setOpposite( "ulx unblockpac", { _, _, true }, "!unblockpac" )

function cmd.ban( callingPly, targetPlys, shouldUndo )
    local issuer = IsValid( callingPly ) and callingPly:SteamID64() or "Console"

    for _, ply in ipairs( targetPlys ) do
        if shouldUndo then
            TimedPunishments.Unpunish( ply:SteamID64(), PUNISHMENT )
        else
            TimedPunishments.Punish( ply:SteamID64(), PUNISHMENT, -1, issuer, "PAC restriction" )
        end
    end

    if shouldUndo then
        ulx.fancyLogAdmin( callingPly, "#A removed #T's PAC restriction", targetPlys )
    else
        ulx.fancyLogAdmin( callingPly, "#A permanently restricted #T from wearing PAC outfits", targetPlys )
    end
end

local ban = ulx.command( CATEGORY_NAME, "ulx pacban", cmd.ban, "!pacban" )
ban:addParam{ type = ULib.cmds.PlayersArg }
ban:addParam{ type = ULib.cmds.BoolArg, invisible = true }
ban:defaultAccess( ULib.ACCESS_ADMIN )
ban:help( "Restrict the targets from wearing PAC outfits across sessions until unbanned." )
ban:setOpposite( "ulx unpacban", { _, _, true }, "!unpacban" )

TimedPunishments.MakeULXCommands(
    PUNISHMENT,
    "restricted ## from wearing PAC outfits",
    "removed ##'s PAC restriction",
    CATEGORY_NAME,
    "Restrict PAC usage across sessions for a number of minutes (0 for permanent)."
)
