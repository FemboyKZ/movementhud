// Jumpstats' landing (MovementAPI's nobug landing): where the falling feet cross targetZ, lerped inside the tick's move.
stock bool PredictLanding(const float origin[3], const float velocity[3], float targetZ, float gravity, float landing[3])
{
    if (origin[2] < targetZ)
    {
        return false;
    }

    float dt = GetTickInterval();
    float halfGravity = gravity * 0.5 * dt;
    float z = origin[2];
    float vz = velocity[2];

    for (int step = 0; step < 1000; step++)
    {
        vz -= halfGravity;
        float next = z + vz * dt;
        if (vz < 0.0 && next <= targetZ)
        {
            float t = (float(step) + (z - targetZ) / (z - next)) * dt;
            landing[0] = origin[0] + velocity[0] * t;
            landing[1] = origin[1] + velocity[1] * t;
            landing[2] = targetZ;
            return true;
        }
        z = next;
        vz -= halfGravity;
    }
    return false;
}

// Off a ladder the landing height is unknown: the same steps, hull-traced, land on the first standable surface they hit.
stock bool PredictLandingTraced(int client, const float origin[3], const float velocity[3], bool ducked, float gravity, float landing[3])
{
    // Traced as the ducked hull: a standing player is expected to duck, which lifts the feet 9u in the air.
    float mins[3] = { -16.0, -16.0, 0.0 };
    float maxs[3] = { 16.0, 16.0, 54.0 };
    float pos[3];
    pos = origin;
    if (!ducked)
    {
        pos[2] += 9.0;
    }

    float dt = GetTickInterval();
    float halfGravity = gravity * 0.5 * dt;
    float vz = velocity[2];

    for (int step = 0; step < 512; step++)
    {
        vz -= halfGravity;
        float next[3];
        next[0] = pos[0] + velocity[0] * dt;
        next[1] = pos[1] + velocity[1] * dt;
        next[2] = pos[2] + vz * dt;
        TR_TraceHullFilter(pos, next, mins, maxs, MASK_PLAYERSOLID, PredictionTraceFilter, client);
        if (TR_DidHit())
        {
            float normal[3];
            TR_GetPlaneNormal(null, normal);
            if (vz >= 0.0 || normal[2] < 0.7)
            {
                return false;
            }
            TR_GetEndPosition(landing);
            return true;
        }
        pos = next;
        vz -= halfGravity;
    }
    return false;
}

stock bool PredictionTraceFilter(int entity, int contentsMask, any data)
{
    return entity != view_as<int>(data) && (entity < 1 || entity > MaxClients);
}
