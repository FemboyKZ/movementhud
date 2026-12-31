#define LAG_MAX_LATE_TICKS 10
#define LAG_HOLD_TIME 0.5

static bool Jumped[MAXPLAYERS + 1];
static bool OldOnLadder[MAXPLAYERS + 1];
static int CmdsSinceJump[MAXPLAYERS + 1];
static int CmdsSinceGrab[MAXPLAYERS + 1];
static float ShownSince[MAXPLAYERS + 1];

// Runs inside the jump's usercmd, so OnPlayerRunCmdPost_LadderGlide handles it at the end of the same one.
void OnPlayerJump_LadderGlide(int client)
{
    Jumped[client] = true;
}

void OnPlayerRunCmdPost_LadderGlide(int client, int buttons)
{
    bool jumped = Jumped[client];
    bool onLadder = GetEntityMoveType(client) == MOVETYPE_LADDER;
    bool grabbed = onLadder && !OldOnLadder[client];
    Jumped[client] = false;
    OldOnLadder[client] = onLadder;

    CmdsSinceJump[client] = jumped ? 0 : CmdsSinceJump[client] + 1;
    CmdsSinceGrab[client] = grabbed ? 0 : CmdsSinceGrab[client] + 1;

    // Jumping in the 0.2 s after a grab keeps the player on the ladder and glides like grabbing with jump held.
    if (onLadder && (grabbed || jumped) && buttons & IN_JUMP && CmdsSinceJump[client] <= LAG_MAX_LATE_TICKS)
    {
        gI_LagTicks[client] = CmdsSinceJump[client] - CmdsSinceGrab[client];
        ShownSince[client] = GetEngineTime();
        // The next ladder's grab isn't timed against the same jump.
        CmdsSinceJump[client] = LAG_MAX_LATE_TICKS;
    }
}

bool IsLagActive(int client)
{
    return GetEngineTime() - ShownSince[client] <= LAG_HOLD_TIME;
}
