// Up to 2u under a bhop's feet.
stock bool TraceFloorZ(int client, const float takeoffOrigin[3], float &floorZ)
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

// Not walls or ceilings, and too steep to stand on.
stock bool IsSteepNormal(const float normal[3], float minZ)
{
	return normal[2] > minZ && normal[2] < 0.7;
}

// A sliding hull stays within 1/32u of the surface, which is more than that straight down.
stock bool IsOnSteepSurface(int client, float minZ)
{
	float origin[3], end[3], mins[3], maxs[3], normal[3];
	Movement_GetOrigin(client, origin);
	GetClientMins(client, mins);
	GetClientMaxs(client, maxs);
	end = origin;
	end[2] -= 1.0;

	TR_TraceHullFilter(origin, end, mins, maxs, MASK_PLAYERSOLID, TraceFilterIgnorePlayer, client);
	TR_GetPlaneNormal(null, normal);
	return TR_DidHit() && IsSteepNormal(normal, minZ);
}

stock bool TraceFilterIgnorePlayer(int entity, int contentsMask, any data)
{
	return entity < 1 || entity > MaxClients;
}

stock float GetPlayerGravity(int client)
{
	static ConVar sv_gravity;
	if (sv_gravity == null)
	{
		sv_gravity = FindConVar("sv_gravity");
	}
	// An entity gravity of 0 means unset.
	float scale = GetEntityGravity(client);
	return sv_gravity.FloatValue * (scale == 0.0 ? 1.0 : scale);
}
