#define RELEASE_MIN_TICKS -20
#define RELEASE_HOLD_TIME 0.5

static bool TookOff[MAXPLAYERS + 1];
static int TakeoffJumpType[MAXPLAYERS + 1];
static int CmdsSinceW[MAXPLAYERS + 1];
static bool StillHeld[MAXPLAYERS + 1];
static float ShownSince[MAXPLAYERS + 1];

// Runs inside the takeoff's usercmd, so OnPlayerRunCmdPost_Release handles it at the end of the same one.
void OnTakeoff_Release(int client, int jumpType)
{
	TookOff[client] = true;
	TakeoffJumpType[client] = jumpType;
}

// The distance prediction's jump type, which doesn't tell falls and weird jumps apart from jumps and bhops.
void OnBotTakeoff_Release(int client, int jumpType)
{
	if (!gB_DidJump[client] && !gB_LadderTakeoff[client])
	{
		jumpType = JumpType_Fall;
	}
	else if (jumpType == JumpType_Bhop && TakeoffJumpType[client] == JumpType_Fall)
	{
		jumpType = JumpType_WeirdJump;
	}
	OnTakeoff_Release(client, jumpType);
}

bool IsTakeoffReported(int client)
{
	return TookOff[client];
}

void OnPlayerRunCmdPost_Release(int client, int buttons)
{
	bool held = !!(buttons & IN_FORWARD);
	CmdsSinceW[client] = held ? 0 : CmdsSinceW[client] + 1;

	if (TookOff[client])
	{
		TookOff[client] = false;

		int jumpType = TakeoffJumpType[client];
		bool weirdJump = jumpType == JumpType_WeirdJump || jumpType == JumpType_LowpreWeirdJump;
		gB_ShowRelease[client] = weirdJump || jumpType == JumpType_LongJump || jumpType == JumpType_LadderJump;

		// A weird jump keeps the release of the fall before it.
		if (!weirdJump)
		{
			gI_ReleaseTicks[client] = (jumpType == JumpType_Fall ? 0 : 1) - CmdsSinceW[client];
		}
		StillHeld[client] = held && !weirdJump;
		ShownSince[client] = GetEngineTime();
	}
	else if (StillHeld[client])
	{
		if (held)
		{
			gI_ReleaseTicks[client]++;
		}
		else
		{
			StillHeld[client] = false;
			ShownSince[client] = GetEngineTime();
		}
	}
}

bool IsReleaseActive(int client)
{
	return gB_ShowRelease[client] && !StillHeld[client] && gI_ReleaseTicks[client] >= RELEASE_MIN_TICKS
		&& GetEngineTime() - ShownSince[client] <= RELEASE_HOLD_TIME;
}
