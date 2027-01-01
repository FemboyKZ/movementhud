int gI_MouseX[MAXPLAYERS + 1];
int gI_Buttons[MAXPLAYERS + 1];

bool gB_DidJump[MAXPLAYERS + 1];
bool gB_DidPerf[MAXPLAYERS + 1];
bool gB_DidBhop[MAXPLAYERS + 1];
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

// The stamina the current jump took off with, before the jump's own cost.
float gF_JumpStamina[MAXPLAYERS + 1];
bool gB_HasJumpStamina[MAXPLAYERS + 1];

bool gB_ShowRelease[MAXPLAYERS + 1];
int gI_ReleaseTicks[MAXPLAYERS + 1];

int gI_LagTicks[MAXPLAYERS + 1];

// Touched a surface too steep to stand on since leaving the ground.
bool gB_Sliding[MAXPLAYERS + 1];

float gF_JumpStartOrigin[MAXPLAYERS + 1][3];
float gF_JumpFloorZ[MAXPLAYERS + 1];
bool gB_HasJumpFloor[MAXPLAYERS + 1];
bool gB_LadderTakeoff[MAXPLAYERS + 1];
float gF_TakeoffEdge[MAXPLAYERS + 1];
int gI_TakeoffEdgeTicks[MAXPLAYERS + 1];
float gF_LandingEdge[MAXPLAYERS + 1];
float gF_LandingTime[MAXPLAYERS + 1];

static bool OldOnGround[MAXPLAYERS + 1];
static int GroundCmds[MAXPLAYERS + 1];
static MoveType OldMoveType[MAXPLAYERS + 1];
static float OldOrigin[MAXPLAYERS + 1][3];

HUDInfo gH_BotInfo[MAXPLAYERS + 1];
bool gB_GotBotInfo[MAXPLAYERS + 1];

bool gB_FirstTickGain[MAXPLAYERS + 1];
bool gB_PendingFirstTickGain[MAXPLAYERS + 1];

// More than sv_maxvelocity moves a player in one tick.
#define TELEPORT_DISTANCE 64.0
#define MAX_TRACKED_TICKS 16
#define EDGE_MAX_TICKS 32
float gF_SpeedChange[MAXPLAYERS + 1][MAX_TRACKED_TICKS];
static int SpeedChangeIndex[MAXPLAYERS + 1];

static int SurfaceFrictionOffset;

void OnPluginStart_Movement()
{
	GameData gameData = new GameData("movementhud.games");
	SurfaceFrictionOffset = FindSendPropInfo("CBasePlayer", "m_ubEFNoInterpParity") - gameData.GetOffset("CBasePlayer::m_surfaceFriction");
	delete gameData;
}

void OnPlayerRunCmd_TrackMovement(int client)
{
	// A replay bot's own velocity isn't the replay's.
	gF_OldSpeed[client] = gB_GotBotInfo[client] ? gF_CurrentSpeed[client] : Movement_GetSpeed(client);
}

void OnClientPutInServer_Movement(int client)
{
	ResetTakeoff(client);

	gI_MouseX[client] = 0;
	gI_Buttons[client] = 0;
	gF_CurrentSpeed[client] = 0.0;
	gF_LastJumpInput[client] = 0.0;

	gF_JumpStartOrigin[client] = view_as<float>({0.0, 0.0, 0.0});
	gF_TakeoffEdge[client] = -1.0;
	gF_LandingEdge[client] = -1.0;
	gF_LandingTime[client] = 0.0;

	OldOnGround[client] = false;
	GroundCmds[client] = 0;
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

void OnPlayerRunCmdPost_Movement(int client, int buttons, const int mouse[2])
{
	gI_MouseX[client] = mouse[0];

	if (IsFakeClient(client))
	{
		if (gB_GOKZReplays)
		{
			// Bots without a replay get an empty info.
			GOKZ_RP_GetPlaybackInfo(client, gH_BotInfo[client]);
		}
		gB_GotBotInfo[client] = gB_GOKZReplays && gH_BotInfo[client].ID == client;
	}

	if (gB_GotBotInfo[client])
	{
		gF_CurrentSpeed[client] = gH_BotInfo[client].Speed;
		gI_Buttons[client] = gH_BotInfo[client].Buttons;

		// IsTakeoff stays set in the air.
		if (gH_BotInfo[client].Jumped || (gH_BotInfo[client].Buttons & IN_JUMP && gH_BotInfo[client].IsTakeoff && OldOnGround[client]))
		{
			gB_DidJump[client] = true;
		}
	}
	else
	{
		gF_CurrentSpeed[client] = Movement_GetSpeed(client);
		gI_Buttons[client] = buttons;
	}

	// A released duck never gets the in-air 9u lift: a minijump.
	if (gB_PendingDuckJump[client])
	{
		gB_PendingDuckJump[client] = false;
		gB_DidMiniJump[client] = !(gI_Buttons[client] & IN_DUCK);
	}
	TrackMovement(client);
}

bool IsTargetOnGround(int client)
{
	return gB_GotBotInfo[client] ? gH_BotInfo[client].OnGround : Movement_GetOnGround(client);
}

// A replay bot's own movetype is walk on ladders.
MoveType GetTargetMoveType(int client)
{
	return gB_GotBotInfo[client] && gH_BotInfo[client].OnLadder ? MOVETYPE_LADDER : GetEntityMoveType(client);
}

bool JumpedRecently(int client)
{
	return (GetEngineTime() - gF_LastJumpInput[client]) <= 0.10;
}

// The engine cuts air acceleration to a quarter while rising slowly, which only vanilla's low sv_airaccelerate makes matter.
bool IsDeadStrafing(int client)
{
	return GetEntityMoveType(client) == MOVETYPE_WALK
		&& !Movement_GetOnGround(client)
		&& GetEntDataFloat(client, SurfaceFrictionOffset) == 0.25
		&& GOKZ_GetCoreOption(client, Option_Mode) == Mode_Vanilla;
}

public Action Movement_OnJumpPre(int client, float origin[3], float velocity[3])
{
	gF_JumpStamina[client] = GetEntPropFloat(client, Prop_Send, "m_flStamina");
	return Plugin_Continue;
}

public void Movement_OnPlayerJump(int client, bool jumpbug)
{
	gB_DidJump[client] = true;
	// MovementAPI 2.5.0 passes jumpbug as true on every jump.
	gB_DidJumpBug[client] = Movement_GetJumpbugged(client);
	OnPlayerJump_LadderGlide(client);
}

public void Movement_OnStopTouchGround(int client, bool jumped, bool ladderJump, bool jumpbug)
{
	if (jumpbug)
	{
		// TrackMovement never sees this landing.
		if (gB_DidTakeoff[client] && !gB_GotBotInfo[client])
		{
			DoLanding(client);
		}
		ResetTakeoff(client);
		gB_DidJump[client] = true;
		gB_DidJumpBug[client] = true;
	}
	gB_HasJumpStamina[client] = jumped;
}

public Action Movement_OnTryPlayerMovePost(int client, float origin[3], float velocity[3])
{
	if (gB_Sliding[client] || Movement_GetOnGround(client))
	{
		return Plugin_Continue;
	}

	float minZ = GetSlideMinZ(client);
	for (int i = 0; i < Movement_GetCollisionCount(client); i++)
	{
		float normal[3];
		Movement_GetCollisionNormal(client, i, normal);
		if (IsSteepNormal(normal, minZ))
		{
			gB_Sliding[client] = true;
		}
	}
	return Plugin_Continue;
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

public void GOKZ_OnTeleport(int client)
{
	// Replay bots are teleported every tick.
	if (!gB_GotBotInfo[client])
	{
		ResetAfterTeleport(client);
	}
}

static void TrackMovement(int client)
{
	if (IsJumping(client))
	{
		gF_LastJumpInput[client] = GetEngineTime();
	}

	MoveType moveType = GetTargetMoveType(client);
	bool onGround = IsTargetOnGround(client);

	float origin[3];
	Movement_GetOrigin(client, origin);

	// A skip or rewind of the replay, or a teleport in it.
	if (gB_GotBotInfo[client] && GetVectorDistance(origin, OldOrigin[client]) > TELEPORT_DISTANCE)
	{
		ResetAfterTeleport(client);
		// Being in the air there isn't a takeoff.
		OldOnGround[client] = false;
		OldMoveType[client] = moveType;
	}

	// Old-format replay bots noclip through their jumps.
	bool walking = moveType == MOVETYPE_WALK || (moveType == MOVETYPE_NOCLIP && gB_GotBotInfo[client]);
	bool inAir = !onGround && walking;

	if (!walking)
	{
		gB_FirstTickGain[client] = false;
		gB_PendingFirstTickGain[client] = false;
	}
	else if (gB_PendingFirstTickGain[client] && !onGround)
	{
		gB_FirstTickGain[client] = gF_CurrentSpeed[client] > gF_OldSpeed[client];
		gB_PendingFirstTickGain[client] = false;
	}

	if (onGround && !OldOnGround[client] && gB_DidTakeoff[client] && !gB_GotBotInfo[client])
	{
		DoLanding(client);
	}

	// Grabbing a ladder is a landing, so jump state resets like it does on ground.
	if (!inAir)
	{
		ResetTakeoff(client);

		// Falling out of noclip isn't a takeoff, so the energy counts from where it ended.
		if (moveType == MOVETYPE_NOCLIP)
		{
			Movement_GetOrigin(client, gF_JumpStartOrigin[client]);
		}
	}
	else
	{
		if (moveType != OldMoveType[client]
			&& OldMoveType[client] == MOVETYPE_LADDER)
		{
			DoTakeoff(client, false);
			// Ladderjump is also a jump.
			gB_DidJump[client] = true;
		}

		// Not in MovementAPI's jumpbug forward, mode plugins may set the perf after us.
		if (OldOnGround[client] || gB_DidJumpBug[client])
		{
			DoTakeoff(client, gB_DidJump[client]);
		}

		// MovementAPI skips bots' collisions.
		if (gB_GotBotInfo[client] && IsOnSteepSurface(client, GetSlideMinZ(client)))
		{
			gB_Sliding[client] = true;
		}
	}

	SpeedChangeIndex[client] = (SpeedChangeIndex[client] + 1) % MAX_TRACKED_TICKS;
	gF_SpeedChange[client][SpeedChangeIndex[client]] = gF_CurrentSpeed[client] - gF_OldSpeed[client];

	OldOnGround[client] = onGround;
	GroundCmds[client] = onGround ? GroundCmds[client] + 1 : 0;
	OldMoveType[client] = moveType;
	OldOrigin[client] = origin;
}

// Clips above ladders often lean up to 10 degrees, and jumps off the ladder brush them.
static float GetSlideMinZ(int client)
{
	bool offLadder = gB_LadderTakeoff[client] || OldMoveType[client] == MOVETYPE_LADDER;
	return offLadder ? 0.17 : 0.01;
}

static bool IsJumping(int client)
{
	return (gI_Buttons[client] & IN_JUMP == IN_JUMP);
}

static void ResetAfterTeleport(int client)
{
	ResetTakeoff(client);
	ResetEnergyHistory(client);
	Movement_GetOrigin(client, gF_JumpStartOrigin[client]);
}

static void ResetTakeoff(int client)
{
	gB_DidTakeoff[client] = false;
	gF_TakeoffSpeed[client] = 0.0;
	gB_HasJumpFloor[client] = false;
	gB_LadderTakeoff[client] = false;
	gB_HasJumpStamina[client] = false;
	gB_ShowRelease[client] = false;
	gB_Sliding[client] = false;

	gB_DidJump[client] = false;
	gB_DidPerf[client] = false;
	gB_DidBhop[client] = false;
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
	if (gB_DidTakeoff[client])
	{
		return;
	}

	bool didPerf = gB_GotBotInfo[client] ? gH_BotInfo[client].HitPerf : GOKZ_GetHitPerf(client);
	float takeoffSpeed = gB_GotBotInfo[client] ? gH_BotInfo[client].TakeoffSpeed : Movement_GetTakeoffSpeed(client);

	Call_OnMovementTakeoff(client, didJump, didPerf, takeoffSpeed);

	gB_DidPerf[client] = didPerf;
	gB_DidTakeoff[client] = gB_GotBotInfo[client] ? gH_BotInfo[client].IsTakeoff : true;
	gF_TakeoffSpeed[client] = takeoffSpeed;

	// Replay bots are teleported every tick, so MovementAPI's takeoff origin isn't theirs.
	if (gB_GotBotInfo[client])
	{
		gF_JumpStartOrigin[client] = OldOrigin[client];
	}
	else
	{
		Movement_GetTakeoffOrigin(client, gF_JumpStartOrigin[client]);
	}
	gB_LadderTakeoff[client] = OldMoveType[client] == MOVETYPE_LADDER;
	gB_HasJumpFloor[client] = TraceFloorZ(client, gF_JumpStartOrigin[client], gF_JumpFloorZ[client]);

	bool bhop = GroundCmds[client] <= JS_MAX_BHOP_GROUND_TICKS;
	gB_DidBhop[client] = didJump && bhop;
	OnTakeoff_DistPred(client, bhop);

	gF_TakeoffEdge[client] = -1.0;
	gI_TakeoffEdgeTicks[client] = -1;
	if (gB_LadderTakeoff[client] && !gB_GotBotInfo[client])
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
