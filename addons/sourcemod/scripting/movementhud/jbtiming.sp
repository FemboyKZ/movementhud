// In the air an unduck drops the origin 9u and checks for ground within 2u,
// so a jumpbug needs the usercmd to start with the crouched feet 9 to 11u over the floor (CanUnduck -> CategorizePosition).
#define JB_BAND_LOW 9.0
#define JB_BAND_HIGH 11.0
#define JB_MAX_TIME 0.125
#define JB_HOLD_TIME 1.0

static int JBOffset[MAXPLAYERS + 1];
static bool JBNoWindow[MAXPLAYERS + 1];
static float JBMissTime[MAXPLAYERS + 1];

static int JBCmd[MAXPLAYERS + 1];
static int JBWatchedTick[MAXPLAYERS + 1];
static int JBOldButtons[MAXPLAYERS + 1];
static bool JBDuckedAtStart[MAXPLAYERS + 1];
static int JBGroundCmds[MAXPLAYERS + 1];
static bool JBHasState[MAXPLAYERS + 1];
static int JBStateCmd[MAXPLAYERS + 1];
static float JBStateZ[MAXPLAYERS + 1];
static float JBStateVz[MAXPLAYERS + 1];
static float JBStateFloor[MAXPLAYERS + 1];
static int JBUncrouchCmd[MAXPLAYERS + 1];
static int JBJumpCmd[MAXPLAYERS + 1];

void OnClientPutInServer_JBTiming(int client)
{
    JBMissTime[client] = 0.0;
    JBCmd[client] = 0;
    JBWatchedTick[client] = 0;
    JBOldButtons[client] = 0;
    JBGroundCmds[client] = 0;
    ResetJBAttempt(client);
}

// Saves the floor trace for players nobody's HUD times.
void WatchJBTiming(int client)
{
    JBWatchedTick[client] = GetGameTickCount();
}

bool IsJBMissActive(int client)
{
    return JBMissTime[client] > 0.0 && GetEngineTime() - JBMissTime[client] <= JB_HOLD_TIME;
}

void FormatJBMiss(int client, char[] buffer, int maxlength, const char[] name)
{
    FormatEx(buffer, maxlength, "%s %s%d%s", name, JBOffset[client] > 0 ? "+" : "", JBOffset[client], JBNoWindow[client] ? " (no window)" : "");
}

static void ResetJBAttempt(int client)
{
    JBHasState[client] = false;
    JBUncrouchCmd[client] = -1;
    JBJumpCmd[client] = -1;
}

void OnPlayerRunCmd_JBTiming(int client)
{
    JBCmd[client]++;
    if (IsFakeClient(client) && gB_GotBotInfo[client])
    {
        return;
    }
    if (GetGameTickCount() - JBWatchedTick[client] > UpdateSpeed_COUNT
        || !IsPlayerAlive(client) || GetEntityMoveType(client) != MOVETYPE_WALK)
    {
        ResetJBAttempt(client);
        return;
    }

    JBDuckedAtStart[client] = !!GetEntProp(client, Prop_Send, "m_bDucked");
    if (GetEntityFlags(client) & FL_ONGROUND)
    {
        if (++JBGroundCmds[client] > JBMaxCmds())
        {
            ResetJBAttempt(client);
        }
        return;
    }
    JBGroundCmds[client] = 0;

    float origin[3], velocity[3];
    Movement_GetOrigin(client, origin);
    Movement_GetVelocity(client, velocity);
    if (velocity[2] > 0.0)
    {
        ResetJBAttempt(client);
        return;
    }

    float floorZ;
    if (!TraceFloorZ(client, origin, floorZ))
    {
        ResetJBAttempt(client);
        return;
    }
    // Where the crouched feet would be: a standing player in the air has them 9u lower.
    JBStateZ[client] = origin[2] + (JBDuckedAtStart[client] ? 0.0 : 9.0);
    JBStateVz[client] = velocity[2];
    JBStateFloor[client] = floorZ;
    JBStateCmd[client] = JBCmd[client];
    JBHasState[client] = true;
}

void OnPlayerRunCmdPost_JBTiming(int client, int buttons)
{
    int old = JBOldButtons[client];
    JBOldButtons[client] = buttons;
    if (!JBHasState[client])
    {
        return;
    }

    float velocity[3];
    Movement_GetVelocity(client, velocity);
    // The fall after an earlier jumpbug still has the flag set.
    if (gB_DidJumpBug[client] && velocity[2] > 0.0)
    {
        ResetJBAttempt(client);
        JBMissTime[client] = 0.0;
        return;
    }

    if (JBDuckedAtStart[client] && (old & IN_DUCK) && !(buttons & IN_DUCK))
    {
        JBUncrouchCmd[client] = JBCmd[client];
    }
    if ((buttons & IN_JUMP) && !(old & IN_JUMP))
    {
        JBJumpCmd[client] = JBCmd[client];
    }
    if (JBUncrouchCmd[client] >= 0 && JBJumpCmd[client] >= 0)
    {
        ResolveJBAttempt(client);
    }
}

static int JBMaxCmds()
{
    return RoundToCeil(JB_MAX_TIME / GetTickInterval());
}

// Crouched feet over the floor at the start of usercmd cmd, by the exact per-tick fall from the recorded state.
static float JBHeight(int client, int cmd, float gravity)
{
    float dt = GetTickInterval();
    float k = float(cmd - JBStateCmd[client]);
    return JBStateZ[client] + k * JBStateVz[client] * dt - 0.5 * gravity * dt * dt * k * k - JBStateFloor[client];
}

static void ResolveJBAttempt(int client)
{
    float gravity = GetPlayerGravity(client);
    int window = JBStateCmd[client];
    for (int i = 0; i < 256 && JBHeight(client, window, gravity) > JB_BAND_HIGH; i++)
    {
        window++;
    }
    for (int i = 0; i < 256 && JBHeight(client, window - 1, gravity) <= JB_BAND_HIGH; i++)
    {
        window--;
    }

    int uncrouch = JBUncrouchCmd[client];
    bool noWindow = JBHeight(client, window, gravity) < JB_BAND_LOW;
    if (noWindow)
    {
        // The fall steps over the band: the nearer of the ticks either side.
        if (JBHeight(client, window - 1, gravity) - JB_BAND_HIGH < JB_BAND_LOW - JBHeight(client, window, gravity))
        {
            window--;
        }
    }
    else if (uncrouch > window && JBHeight(client, uncrouch, gravity) >= JB_BAND_LOW)
    {
        // A slow fall can start more than one usercmd in the band.
        window = uncrouch;
    }

    int maxCmds = JBMaxCmds();
    int jump = JBJumpCmd[client];
    bool uncrouchTooEarly = window - uncrouch > maxCmds;
    bool jumpTooEarly = window - jump > maxCmds;
    if (uncrouchTooEarly || jumpTooEarly)
    {
        // The other input may still pair with a later one.
        JBUncrouchCmd[client] = uncrouchTooEarly ? -1 : uncrouch;
        JBJumpCmd[client] = jumpTooEarly ? -1 : jump;
        return;
    }
    JBUncrouchCmd[client] = -1;
    JBJumpCmd[client] = -1;
    if (uncrouch - window > maxCmds || jump - window > maxCmds)
    {
        return;
    }
    JBOffset[client] = uncrouch - window;
    JBNoWindow[client] = noWindow;
    JBMissTime[client] = GetEngineTime();
}
