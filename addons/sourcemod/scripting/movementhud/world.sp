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

stock bool TraceFilterIgnorePlayer(int entity, int contentsMask, any data)
{
    return entity != view_as<int>(data) && (entity < 1 || entity > MaxClients);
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
