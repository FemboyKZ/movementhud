#define EDGE_REACH 64.0

// jumpstats' edge (CalcAlwaysEdge, with a reach of EDGE_REACH, not 20u), -1 when none within it.
// 1u under the floor, not the feet: a bhop takes off from its landing height, up to 2u up.
stock float TakeoffEdge(int client, const float origin[3], const float velocity[3], float floorZ)
{
    int coordDist = FloatAbs(velocity[0]) < FloatAbs(velocity[1]);
    float distSign = velocity[coordDist] > 0.0 ? 1.0 : -1.0;

    float end[3], start[3];
    end = origin;
    end[coordDist] -= 16.0 * distSign;
    end[2] = floorZ - 1.0;
    start = end;
    start[coordDist] += EDGE_REACH * distSign;

    TR_TraceRayFilter(start, end, MASK_PLAYERSOLID, RayType_EndPoint, EdgeTraceFilter, client);
    if (!TR_DidHit())
    {
        return -1.0;
    }
    float hit[3];
    TR_GetEndPosition(hit);
    // Started inside the block.
    if (FloatAbs(hit[coordDist] - start[coordDist]) <= 0.000001)
    {
        return -1.0;
    }
    // The ray stops 1/32u in front of the block.
    return FloatAbs(hit[coordDist] - origin[coordDist] + (16.0 - 0.03125) * distSign);
}

// How far the hull's front face landed past the landing block's edge, -1 when none within EDGE_REACH.
stock float LandingEdge(int client, const float landing[3], const float takeoff[3], float floorZ)
{
    float delta[2];
    delta[0] = landing[0] - takeoff[0];
    delta[1] = landing[1] - takeoff[1];
    int coordDist = FloatAbs(delta[0]) < FloatAbs(delta[1]);
    float distSign = delta[coordDist] > 0.0 ? 1.0 : -1.0;
    float front = landing[coordDist] + 16.0 * distSign;

    // jumpstats: the front face can land 1/32u short of the block.
    float start[3], end[3];
    end = landing;
    end[coordDist] = front + 1.0 * distSign;
    end[2] = floorZ - 1.0;
    start = end;
    start[coordDist] -= (EDGE_REACH + 2.0) * distSign;

    TR_TraceRayFilter(start, end, MASK_PLAYERSOLID, RayType_EndPoint, EdgeTraceFilter, client);
    if (!TR_DidHit())
    {
        return -1.0;
    }
    float hit[3];
    TR_GetEndPosition(hit);
    if (FloatAbs(hit[coordDist] - start[coordDist]) <= 0.000001)
    {
        return -1.0;
    }
    return (front - hit[coordDist]) * distSign - 0.03125;
}

// jumpstats' ladder edge, traced toward the ladder: jumpstats' misses ladders facing +x or +y.
stock float LadderEdge(int client, const float origin[3])
{
    float normal[3];
    GetEntPropVector(client, Prop_Send, "m_vecLadderNormal", normal);
    float mins[3], maxs[3];
    int coordDist = FloatAbs(normal[0]) > FloatAbs(normal[1]) ? 0 : 1;
    mins[1 - coordDist] = -20.0;
    maxs[1 - coordDist] = 20.0;

    float end[3];
    end = origin;
    end[coordDist] += normal[coordDist] > 0.0 ? -27.0 : 27.0;
    TR_TraceHullFilter(origin, end, mins, maxs, MASK_PLAYERSOLID, EdgeTraceFilter, client);
    if (!TR_DidHit())
    {
        return -1.0;
    }
    float hit[3];
    TR_GetEndPosition(hit);
    return FloatAbs(hit[coordDist] - origin[coordDist]) - 16.0;
}

// Usercmds the jump could have waited: ground steps while CategorizePosition's on-ground trace finds a floor. -1: none near.
stock int TicksEarly(int client, const float origin[3], const float velocity[3], int max)
{
    float mins[3] = { -16.0, -16.0, 0.0 };
    float maxs[3] = { 16.0, 16.0, 0.0 };
    float dt = GetTickInterval();
    float drop = 2.0 + GetEntPropFloat(client, Prop_Send, "m_flStepSize");

    for (int step = 1; step <= max; step++)
    {
        float pos[3], end[3];
        pos[0] = origin[0] + velocity[0] * dt * float(step);
        pos[1] = origin[1] + velocity[1] * dt * float(step);
        pos[2] = origin[2];
        end = pos;
        end[2] -= drop;
        TR_TraceHullFilter(pos, end, mins, maxs, MASK_PLAYERSOLID, EdgeTraceFilter, client);
        float normal[3];
        TR_GetPlaneNormal(null, normal);
        if (!TR_DidHit() || normal[2] < 0.7)
        {
            return step - 1;
        }
    }
    return -1;
}

stock bool EdgeTraceFilter(int entity, int contentsMask, any data)
{
    return entity != view_as<int>(data) && (entity < 1 || entity > MaxClients);
}
