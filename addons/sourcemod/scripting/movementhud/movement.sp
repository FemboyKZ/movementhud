int gI_MouseX[MAXPLAYERS + 1];
int gI_Buttons[MAXPLAYERS + 1];

bool gB_DidJump[MAXPLAYERS + 1];
bool gB_DidPerf[MAXPLAYERS + 1];
bool gB_DidJumpBug[MAXPLAYERS + 1];
bool gB_DidCrouchJump[MAXPLAYERS + 1];
bool gB_DidMiniJump[MAXPLAYERS + 1];
// Launched mid-duck: the next usercmd's duck input decides cj or mj.
bool gB_PendingDuckJump[MAXPLAYERS + 1];
bool gB_DidEdgeBug[MAXPLAYERS + 1];
bool gB_DidPixelSurf[MAXPLAYERS + 1];
bool gB_DidTextureBug[MAXPLAYERS + 1];
bool gB_DidHeadBounce[MAXPLAYERS + 1];
float gF_LastEdgeBugTime[MAXPLAYERS + 1];
float gF_LastTextureBugTime[MAXPLAYERS + 1];
float gF_LastHeadBounceTime[MAXPLAYERS + 1];

bool gB_DidTakeoff[MAXPLAYERS + 1];
float gF_TakeoffSpeed[MAXPLAYERS + 1];

float gF_OldSpeed[MAXPLAYERS + 1];
float gF_CurrentSpeed[MAXPLAYERS + 1];
float gF_LastJumpInput[MAXPLAYERS + 1];

float gF_JumpStartOrigin[MAXPLAYERS + 1][3];
float gF_JumpFloorZ[MAXPLAYERS + 1];
bool gB_HasJumpFloor[MAXPLAYERS + 1];
bool gB_LadderTakeoff[MAXPLAYERS + 1];
float gF_TakeoffEdge[MAXPLAYERS + 1];
int gI_TakeoffEdgeTicks[MAXPLAYERS + 1];
float gF_LandingEdge[MAXPLAYERS + 1];
float gF_LandingTime[MAXPLAYERS + 1];

static bool OldOnGround[MAXPLAYERS + 1];
static MoveType OldMoveType[MAXPLAYERS + 1];

HUDInfo gH_BotInfo[MAXPLAYERS + 1];
bool gB_GotBotInfo[MAXPLAYERS + 1];

bool gB_FirstTickGain[MAXPLAYERS + 1];
bool gB_PendingFirstTickGain[MAXPLAYERS + 1];
int gI_FirstTickGainArmTick[MAXPLAYERS + 1];

#define MAX_TRACKED_TICKS 16
#define EDGE_MAX_TICKS 32
float gF_SpeedChange[MAXPLAYERS + 1][MAX_TRACKED_TICKS];

// =====[ LISTENERS ]=====

void OnPlayerRunCmd_TrackMovement(int client)
{
    gF_OldSpeed[client] = Movement_GetSpeed(client);
}

void OnClientPutInServer_Movement(int client)
{
    ResetTakeoff(client);

    gI_MouseX[client] = 0;
    gI_Buttons[client] = 0;
    gF_CurrentSpeed[client] = 0.0;
    gF_LastJumpInput[client] = 0.0;

    gF_JumpStartOrigin[client] = view_as<float>({0.0, 0.0, 0.0});
    gB_HasJumpFloor[client] = false;
    gF_TakeoffEdge[client] = -1.0;
    gF_LandingEdge[client] = -1.0;
    gF_LandingTime[client] = 0.0;

    OldOnGround[client] = false;
    OldMoveType[client] = MOVETYPE_NONE;

    gB_GotBotInfo[client] = false;
    gB_DidEdgeBug[client] = false;
    gB_DidPixelSurf[client] = false;
    gB_DidTextureBug[client] = false;
    gB_DidHeadBounce[client] = false;
    gF_LastEdgeBugTime[client] = 0.0;
    gF_LastTextureBugTime[client] = 0.0;
    gF_LastHeadBounceTime[client] = 0.0;
}

void OnPlayerRunCmdPost_Movement(int client, int buttons, const int mouse[2], int tickcount)
{
    gI_MouseX[client] = mouse[0];

    if (IsFakeClient(client) && gB_GOKZReplays)
    {
        gB_GotBotInfo[client] = !!GOKZ_RP_GetPlaybackInfo(client, gH_BotInfo[client]);
    }

    if (gB_GotBotInfo[client])
    {
        gF_CurrentSpeed[client] = gH_BotInfo[client].Speed;
        gI_Buttons[client] = gH_BotInfo[client].Buttons;
        
        if (gH_BotInfo[client].Jumped || (gH_BotInfo[client].Buttons & IN_JUMP && gH_BotInfo[client].IsTakeoff))
        {
            gB_DidJump[client] = true;
        }
        if (gH_BotInfo[client].HitJB)
        {
            gB_DidJumpBug[client] = true;
        }
    }
    else
    {
        gF_CurrentSpeed[client] = GetSpeed(client);
        gI_Buttons[client] = buttons;
    }

    // A released duck never gets the in-air 9u lift: a minijump.
    if (gB_PendingDuckJump[client])
    {
        gB_PendingDuckJump[client] = false;
        gB_DidMiniJump[client] = !(gI_Buttons[client] & IN_DUCK);
    }
    TrackMovement(client, tickcount);
}

bool JumpedRecently(int client)
{
    return (GetEngineTime() - gF_LastJumpInput[client]) <= 0.10;
}

// =====[ PRIVATE ]=====

public void Movement_OnPlayerJump(int client, bool jumpbug)
{
    gB_DidJump[client] = true;
    gB_DidJumpBug[client] = Movement_GetJumpbugged(client);
}

public void Movement_OnStopTouchGround(int client, bool jumped, bool ladderJump, bool jumpbug)
{
    if (!jumpbug)
    {
        return;
    }

    ResetTakeoff(client);
    gB_DidJump[client] = true;
    gB_DidJumpBug[client] = true;
    DoTakeoff(client, true);
}

public void Movement_OnPlayerEdgebug(int client, float origin[3], float velocity[3])
{
    gB_DidEdgeBug[client] = true;
    gF_LastEdgeBugTime[client] = GetEngineTime();
}

public void Movement_OnPlayerPixelsurf(int client, float origin[3], float velocity[3])
{
    gB_DidEdgeBug[client] = false;
    gF_LastEdgeBugTime[client] = 0.0;
    gB_DidPixelSurf[client] = true;
}

// Momentary like an edgebug, so it decays instead of clearing on the next tick.
public void Movement_OnPlayerTexturebug(int client, float origin[3], float velocity[3])
{
    gB_DidEdgeBug[client] = false;
    gF_LastEdgeBugTime[client] = 0.0;
    gB_DidTextureBug[client] = true;
    gF_LastTextureBugTime[client] = GetEngineTime();
}

public void Movement_OnPlayerHeadbounce(int client, float origin[3], float velocity[3])
{
    gB_DidHeadBounce[client] = true;
    gF_LastHeadBounceTime[client] = GetEngineTime();
}

static void TrackMovement(int client, int tickcount)
{
    if (IsJumping(client))
    {
        gF_LastJumpInput[client] = GetEngineTime();
    }

    MoveType moveType = GetEntityMoveType(client);
    bool onGround = gB_GotBotInfo[client] ? gH_BotInfo[client].OnGround : IsOnGround(client);

    if (moveType != MOVETYPE_WALK)
    {
        // Can't airstrafe without the right movetype.
        gB_FirstTickGain[client] = false;
        gB_PendingFirstTickGain[client] = false;
    }
    else if (gB_PendingFirstTickGain[client] && !onGround
        && GetGameTickCount() != gI_FirstTickGainArmTick[client])
    {
        gB_FirstTickGain[client] = gF_CurrentSpeed[client] > gF_OldSpeed[client];
        gB_PendingFirstTickGain[client] = false;
    }

    // Grabbing a ladder is a landing, so jump state resets like it does on ground.
    bool onLadder = moveType == MOVETYPE_LADDER;

    if (onGround && !OldOnGround[client] && gB_DidTakeoff[client] && !gB_GotBotInfo[client])
    {
        DoLanding(client);
    }

    if (onGround || onLadder)
    {
        ResetTakeoff(client);
    }
    else
    {
        // Just left a ladder.
        if (moveType != OldMoveType[client]
            && OldMoveType[client] == MOVETYPE_LADDER)
        {
            DoTakeoff(client, false);
            // Ladderjump is also a jump.
            gB_DidJump[client] = true;
        }

        // Jumped or fell off a ledge, probably.
        if (OldOnGround[client] && moveType != MOVETYPE_LADDER)
        {
            DoTakeoff(client, gB_DidJump[client]);
        }
    }

    gF_SpeedChange[client][tickcount % MAX_TRACKED_TICKS] = gF_CurrentSpeed[client] - gF_OldSpeed[client];

    OldOnGround[client] = onGround;
    OldMoveType[client] = moveType;
}

static bool IsJumping(int client)
{
	return (gI_Buttons[client] & IN_JUMP == IN_JUMP);
}

static bool IsOnGround(int client)
{
	return (GetEntityFlags(client) & FL_ONGROUND == FL_ONGROUND);
}

static float GetSpeed(int client)
{
    return Movement_GetSpeed(client);
}

static void ResetTakeoff(int client)
{
    gB_DidTakeoff[client] = false;
    gF_TakeoffSpeed[client] = 0.0;

    gB_DidJump[client] = false;
    gB_DidPerf[client] = false;
    gB_DidJumpBug[client] = false;
    gB_DidCrouchJump[client] = false;
    gB_DidMiniJump[client] = false;
    gB_PendingDuckJump[client] = false;
    gB_DidEdgeBug[client] = false;
    gB_DidPixelSurf[client] = false;
    gB_DidTextureBug[client] = false;
    gB_DidHeadBounce[client] = false;
    gB_FirstTickGain[client] = false;
    gB_PendingFirstTickGain[client] = false;
}

static void DoTakeoff(int client, bool didJump)
{
    // Guard against duplicate takeoff dispatch within the same airtime
    if (gB_DidTakeoff[client])
    {
        return;
    }

    bool didPerf = gB_GotBotInfo[client] ? gH_BotInfo[client].HitPerf : GOKZ_GetHitPerf(client);
    float takeoffSpeed = gB_GotBotInfo[client] ? gH_BotInfo[client].Speed : Movement_GetTakeoffSpeed(client);

    Call_OnMovementTakeoff(client, didJump, didPerf, takeoffSpeed);

    gB_DidPerf[client] = didPerf;
    gB_DidTakeoff[client] = gB_GotBotInfo[client] ? gH_BotInfo[client].IsTakeoff : true;
    gF_TakeoffSpeed[client] = takeoffSpeed;

    // Replay bots are teleported every tick, so MovementAPI's takeoff origin isn't theirs.
    if (gB_GotBotInfo[client])
    {
        Movement_GetOrigin(client, gF_JumpStartOrigin[client]);
    }
    else
    {
        Movement_GetTakeoffOrigin(client, gF_JumpStartOrigin[client]);
    }
    gB_LadderTakeoff[client] = OldMoveType[client] == MOVETYPE_LADDER;
    gB_HasJumpFloor[client] = TraceFloorZ(client, gF_JumpStartOrigin[client], gF_JumpFloorZ[client]);

    gF_TakeoffEdge[client] = -1.0;
    gI_TakeoffEdgeTicks[client] = -1;
    if (gB_LadderTakeoff[client])
    {
        gF_TakeoffEdge[client] = LadderEdge(client, gF_JumpStartOrigin[client]);
    }
    else if (didJump && !gB_GotBotInfo[client])
    {
        float velocity[3];
        Movement_GetTakeoffVelocity(client, velocity);
        float floorZ = gB_HasJumpFloor[client] ? gF_JumpFloorZ[client] : gF_JumpStartOrigin[client][2];
        gF_TakeoffEdge[client] = TakeoffEdge(client, gF_JumpStartOrigin[client], velocity, floorZ);
        gI_TakeoffEdgeTicks[client] = TicksEarly(client, gF_JumpStartOrigin[client], velocity, EDGE_MAX_TICKS);
    }

    if (didJump)
    {
        gB_DidCrouchJump[client] = Movement_GetDucking(client);
        gB_PendingDuckJump[client] = GetEntProp(client, Prop_Send, "m_bDucking") && !GetEntProp(client, Prop_Send, "m_bDucked");
    }

    gB_FirstTickGain[client] = false;
    gB_PendingFirstTickGain[client] = true;
    gI_FirstTickGainArmTick[client] = GetGameTickCount();
}

static void DoLanding(int client)
{
    float landing[3], floorZ;
    Movement_GetNobugLandingOrigin(client, landing);
    gF_LandingTime[client] = GetEngineTime();
    gF_LandingEdge[client] = TraceFloorZ(client, landing, floorZ)
        ? LandingEdge(client, landing, gF_JumpStartOrigin[client], floorZ)
        : -1.0;
}

// Up to 2u under a bhop's feet.
static bool TraceFloorZ(int client, const float takeoffOrigin[3], float &floorZ)
{
    float mins[3] = { -16.0, -16.0, 0.0 };
    float maxs[3] = { 16.0, 16.0, 0.0 };
    float end[3];
    end = takeoffOrigin;
    end[2] -= 4096.0;

    TR_TraceHullFilter(takeoffOrigin, end, mins, maxs, MASK_PLAYERSOLID, TraceFilterIgnorePlayer, client);
    if (!TR_DidHit())
    {
        return false;
    }

    float endpos[3];
    TR_GetEndPosition(endpos);
    floorZ = endpos[2];
    return true;
}

static bool TraceFilterIgnorePlayer(int entity, int contentsMask, any data)
{
    return entity != view_as<int>(data) && (entity < 1 || entity > MaxClients);
}
