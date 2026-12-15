int gI_MouseX[MAXPLAYERS + 1];
int gI_Buttons[MAXPLAYERS + 1];
int gI_GroundTicks[MAXPLAYERS + 1];

bool gB_DidJump[MAXPLAYERS + 1];
bool gB_DidPerf[MAXPLAYERS + 1];
bool gB_DidJumpBug[MAXPLAYERS + 1];
bool gB_DidCrouchJump[MAXPLAYERS + 1];
bool gB_DidMiniJump[MAXPLAYERS + 1];
// Launched mid-duck: the next usercmd's duck input makes it a crouch jump or a minijump.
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
float gF_JumpStartTime[MAXPLAYERS + 1];
float gF_JumpAirTime[MAXPLAYERS + 1];

static bool OldOnGround[MAXPLAYERS + 1];
static MoveType OldMoveType[MAXPLAYERS + 1];

HUDInfo gH_BotInfo[MAXPLAYERS + 1];
bool gB_GotBotInfo[MAXPLAYERS + 1];

bool gB_FirstTickGain[MAXPLAYERS + 1];
bool gB_PendingFirstTickGain[MAXPLAYERS + 1];
int gI_FirstTickGainArmTick[MAXPLAYERS + 1];

float gF_JumpStamina[MAXPLAYERS + 1];
float gF_SimLandingHeight[MAXPLAYERS + 1];
bool gB_HasSimLanding[MAXPLAYERS + 1];

#define MAX_TRACKED_TICKS 16
#define PREDICTION_EXTRA_AIRTIME 1
#define SURFACE_EPSILON 0.03125
#define HALF_SURFACE_EPSILON 0.015625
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
    gI_GroundTicks[client] = 0;
    gF_CurrentSpeed[client] = 0.0;
    gF_LastJumpInput[client] = 0.0;

    gF_JumpStartTime[client] = 0.0;
    gF_JumpAirTime[client] = 0.0;
    gF_JumpStartOrigin[client] = view_as<float>({0.0, 0.0, 0.0});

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
    gF_JumpStamina[client] = 0.0;
    gF_SimLandingHeight[client] = 0.0;
    gB_HasSimLanding[client] = false;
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

    // In the air, Duck finishes a held duck (origin up 9u) or tries to unduck a released one: never up 9u, a minijump.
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

public Action Movement_OnJumpPre(int client, float origin[3], float velocity[3])
{
    gF_JumpStamina[client] = GetEntPropFloat(client, Prop_Send, "m_flStamina");
    return Plugin_Continue;
}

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

// One tick, then a fall: decays like a texturebug.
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

    if (onGround || onLadder)
    {
        ResetTakeoff(client);
        if (onGround)
        {
            gI_GroundTicks[client]++;
        }
        else
        {
            // A ladder is not ground, so it must not feed the bhop height offset.
            gI_GroundTicks[client] = 0;
        }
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

        gI_GroundTicks[client] = 0;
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

    Movement_GetOrigin(client, gF_JumpStartOrigin[client]);
    gF_JumpStartTime[client] = GetEngineTime();

    if (didJump)
    {
        gB_DidCrouchJump[client] = Movement_GetDucking(client);
        gB_PendingDuckJump[client] = GetEntProp(client, Prop_Send, "m_bDucking") && !GetEntProp(client, Prop_Send, "m_bDucked");
    }

    float stamina = gB_GotBotInfo[client] ? 0.0 : gF_JumpStamina[client];

    bool fromLadder = OldMoveType[client] == MOVETYPE_LADDER;
    bool isLadderJump = fromLadder && (gI_Buttons[client] & IN_JUMP) != IN_JUMP;
    float takeoffVel[3];
    if (isLadderJump)
    {
        Movement_GetTakeoffVelocity(client, takeoffVel);
        if (takeoffVel[2] > 0.0)
        {
            takeoffVel[2] = 0.0;
        }
    }

    float heightOffset = 0.0;
    if (didJump && !isLadderJump && gB_HasSimLanding[client])
    {
        if (gI_GroundTicks[client] == 1)
        {
            heightOffset = -gF_SimLandingHeight[client];
        }
        else if (gI_GroundTicks[client] > 1)
        {
            if (gF_SimLandingHeight[client] > HALF_SURFACE_EPSILON
                && gF_SimLandingHeight[client] < SURFACE_EPSILON)
            {
                heightOffset = -gF_SimLandingHeight[client];
            }
            else
            {
                heightOffset = -SURFACE_EPSILON;
            }
        }
    }

    float landingHeight;
    if (isLadderJump)
    {
        float takeoffOrigin[3];
        Movement_GetTakeoffOrigin(client, takeoffOrigin);
        float groundDelta = TraceLadderGroundDelta(client, takeoffOrigin);
        gF_JumpAirTime[client] = ComputeLadderTakeoffAirTime(takeoffVel[2], groundDelta, landingHeight);
    }
    else
    {
        gF_JumpAirTime[client] = ComputeJumpAirTime(gB_DidCrouchJump[client], stamina, heightOffset, landingHeight);
    }

    gF_SimLandingHeight[client] = landingHeight;
    gB_HasSimLanding[client] = didJump && !isLadderJump;

    gB_FirstTickGain[client] = false;
    gB_PendingFirstTickGain[client] = true;
    gI_FirstTickGainArmTick[client] = GetGameTickCount();
}

static float ComputeJumpAirTime(bool isCrouchJump, float stamina, float heightOffset, float &landingHeightOut)
{
    // Simulate the full jump trajectory to determine total air time.
    // Matches CS:GO's split-gravity model from the Source SDK:
    //   1. StartGravity: velocity -= half_gravity
    //   2. Position update: position += velocity * tick_interval
    //   3. FinishGravity: velocity -= half_gravity
    //
    // CJ: CheckJumpButton SETs velocity to impulse (overwrites StartGravity)
    //     Player crouches in air -> origin rises 9u -> must descend 9u extra to land
    // Normal: CheckJumpButton ADDs impulse to post-StartGravity velocity
    //     No crouch offset -> lands at takeoff height
    float tickInterval = GetTickInterval();
    float gravity = FindConVar("sv_gravity").FloatValue;
    float halfGravity = gravity * 0.5 * tickInterval;
    float impulse = FindConVar("sv_jump_impulse").FloatValue; // 301.993377

    // Stamina reduces jump velocity: modifier = clamp(1.0 - stamina / 100.0, 0.0, 1.0)
    // In CS:GO SDK, CheckJumpButton multiplies velocity by this modifier after setting/adding impulse.
    float staminaMod = 1.0 - stamina / 100.0;
    if (staminaMod < 0.0) staminaMod = 0.0;
    if (staminaMod > 1.0) staminaMod = 1.0;

    float velocity;
    if (isCrouchJump)
    {
        // CJ: vel = impulse * staminaMod (SET, overwrites StartGravity deduction)
        velocity = impulse * staminaMod;
    }
    else
    {
        // Normal: vel = (0 - half_g + impulse) * staminaMod
        // StartGravity already ran, then impulse is added, then stamina multiplies the whole thing.
        velocity = (impulse - halfGravity) * staminaMod;
    }

    // Start at SURFACE_EPSILON and encode chained bhop effects via landing threshold offset.
    float position = SURFACE_EPSILON;

    // Players always crouch in air in KZ, so origin is +9u above ground.
    // Landing when crouched origin returns to ground level -> must descend 9u extra.
    float landingThreshold = -9.0 + heightOffset;
    bool wasAbove = false;
    int tickCount = 0;

    while (tickCount < 1000)
    {
        velocity -= halfGravity;
        position += velocity * tickInterval;
        velocity -= halfGravity;

        if (position > landingThreshold + 2.0)
        {
            wasAbove = true;
        }

        tickCount++;

        if (position <= landingThreshold + 2.0 && wasAbove)
        {
            break;
        }
    }

    // Compute landing height above ground for next bhop's start height.
    // rawHeight is the position relative to the crouched ground level.
    //   >= HALF_SURFACE_EPSILON and <= 2.0: use actual height
    //   < HALF_SURFACE_EPSILON (including negative/overshoot): SURFACE_EPSILON
    //   > 2.0 (safety): SURFACE_EPSILON
    float rawHeight = position - landingThreshold;
    if (rawHeight < HALF_SURFACE_EPSILON || rawHeight > 2.0)
    {
        landingHeightOut = SURFACE_EPSILON;
    }
    else
    {
        landingHeightOut = rawHeight;
    }

    return (tickCount + PREDICTION_EXTRA_AIRTIME) * tickInterval;
}

static float TraceLadderGroundDelta(int client, const float takeoffOrigin[3])
{
    float mins[3] = { -16.0, -16.0, 0.0 };
    float maxs[3] = { 16.0, 16.0, 72.0 };
    float start[3], end[3];
    start = takeoffOrigin;
    end = takeoffOrigin;
    end[2] -= 4096.0;

    TR_TraceHullFilter(start, end, mins, maxs, MASK_PLAYERSOLID,
        TraceFilterIgnorePlayer, client);

    if (!TR_DidHit() || TR_GetFraction() >= 1.0)
    {
        return 0.0;
    }

    float endpos[3];
    TR_GetEndPosition(endpos);
    return endpos[2] - takeoffOrigin[2];
}

static bool TraceFilterIgnorePlayer(int entity, int contentsMask, any data)
{
    return entity != view_as<int>(data) && (entity < 1 || entity > MaxClients);
}

// Air time prediction for ladder takeoffs
//
// Differences from a regular ground jump:
// - The takeoff vertical velocity comes from the ladder code (or the ladder
//   jump-button impulse), not sv_jump_impulse, so we feed it in directly.
// - Stamina does not apply (the player was not on ground).
// - The landing surface is found via a hull trace (groundDelta), since ladder
//   geometry varies far more than ground-jump geometry.
static float ComputeLadderTakeoffAirTime(float takeoffZVel, float groundDelta, float &landingHeightOut)
{
    float tickInterval = GetTickInterval();
    float gravity = FindConVar("sv_gravity").FloatValue;
    float halfGravity = gravity * 0.5 * tickInterval;

    float velocity = takeoffZVel;
    float position = SURFACE_EPSILON;
    float landingThreshold = groundDelta - 9.0;

    bool wasAbove = position > landingThreshold + 2.0;
    int tickCount = 0;

    while (tickCount < 1000)
    {
        velocity -= halfGravity;
        position += velocity * tickInterval;
        velocity -= halfGravity;

        if (position > landingThreshold + 2.0)
        {
            wasAbove = true;
        }

        tickCount++;

        if (position <= landingThreshold + 2.0 && wasAbove)
        {
            break;
        }
    }

    float rawHeight = position - landingThreshold;
    if (rawHeight < HALF_SURFACE_EPSILON || rawHeight > 2.0)
    {
        landingHeightOut = SURFACE_EPSILON;
    }
    else
    {
        landingHeightOut = rawHeight;
    }

    return (tickCount + PREDICTION_EXTRA_AIRTIME) * tickInterval;
}
