Handle DistPredHudSync;
static Handle EdgeHudSync;

MHudEnumPreference DistPredMode;
MHudXYPreference DistPredPosition;
MHudRGBPreference DistPredColor;
MHudBoolPreference DistPredTierColor;
MHudEnumPreference DistPredEdge;
MHudXYPreference DistPredEdgePosition;
MHudRGBPreference DistPredEdgeColor;
MHudBoolPreference DistPredJB;

// GOKZ jumpstat tier RGB colors (from sourcemod-colors.inc)
static int DistPredTierRGB[DISTANCETIER_COUNT][3] =
{
    { 204, 204, 204 }, // None - grey
    { 204, 204, 204 }, // Meh - grey
    { 153, 204, 255 }, // Impressive - blue
    { 62, 255, 62 },   // Perfect - green
    { 139, 0, 0 },     // Godlike - darkred
    { 255, 215, 0 },   // Ownage - gold
    { 218, 112, 214 }  // Wrecker - orchid
};

static const char DistPredModes[DistPredMode_COUNT][] =
{
    "Disabled",
    "Distance",
    "Distance, energy on slides",
    "Energy on slides",
    "Energy"
};

static const char EdgeModes[EdgeMode_COUNT][] =
{
    "Disabled",
    "Takeoff",
    "Landing",
    "Takeoff and landing"
};

#define EDGE_HOLD_TIME 1.0

// Tier distance thresholds loaded from GOKZ config
// Indexed by [jumpType][mode][tier]
static float gF_DistPredTiers[JUMPTYPE_COUNT - 3][MODE_COUNT][DISTANCETIER_COUNT];
static bool gB_DistPredTiersLoaded;

// Track current jump type per player (set by GOKZ_JS_OnTakeoff)
static int gI_DistPredJumpType[MAXPLAYERS + 1] = { JumpType_LongJump, ... };

void OnPluginStart_Elements_Mode_DistPred()
{
    DistPredMode = new MHudEnumPreference("distpred_mode", "Distance Prediction - Mode", DistPredModes, sizeof(DistPredModes) - 1, DistPredMode_None);
    DistPredPosition = new MHudXYPreference("distpred_position", "Distance Prediction - Position", -1, 625);
}

void OnPluginStart_Elements_Other_DistPred()
{
    DistPredHudSync = CreateHudSynchronizer();

    DistPredColor = new MHudRGBPreference("distpred_color", "Distance Prediction - Distance Color", 255, 80, 0);
    DistPredTierColor = new MHudBoolPreference("distpred_tier_color", "Distance Prediction - Use Tier Colors", false);
    EdgeHudSync = CreateHudSynchronizer();
    DistPredEdge = new MHudEnumPreference("distpred_edge", "Distance Prediction - Edge", EdgeModes, sizeof(EdgeModes) - 1, EdgeMode_None);
    DistPredEdgePosition = new MHudXYPreference("distpred_edge_position", "Distance Prediction - Edge Position", -1, 655);
    DistPredEdgeColor = new MHudRGBPreference("distpred_edge_color", "Distance Prediction - Edge Color", 255, 255, 255);
    DistPredJB = new MHudBoolPreference("distpred_jb", "Distance Prediction - Jump Bug Timing", false);
}

void OnMapStart_DistPredTiers()
{
    gB_DistPredTiersLoaded = LoadDistPredTiers();
}

void OnClientPutInServer_DistPred(int client)
{
    gI_DistPredJumpType[client] = JumpType_LongJump;
}

public void GOKZ_JS_OnTakeoff(int client, int jumpType)
{
    gI_DistPredJumpType[client] = jumpType;
    OnTakeoff_Release(client, jumpType);
}

static bool LoadDistPredTiers()
{
    KeyValues kv = new KeyValues("tiers");
    if (!kv.ImportFromFile(JS_CFG_TIERS))
    {
        delete kv;
        return false;
    }

    for (int jumpType = 0; jumpType < JUMPTYPE_COUNT - 3; jumpType++)
    {
        if (!kv.JumpToKey(gC_JumpTypeKeys[jumpType]))
        {
            delete kv;
            return false;
        }

        for (int mode = 0; mode < MODE_COUNT; mode++)
        {
            if (!kv.JumpToKey(gC_ModeKeys[mode]))
            {
                delete kv;
                return false;
            }

            for (int tier = DistanceTier_Meh; tier < DISTANCETIER_COUNT; tier++)
            {
                gF_DistPredTiers[jumpType][mode][tier] = kv.GetFloat(gC_DistanceTierKeys[tier], 0.0);
            }

            kv.GoBack(); // back from mode
        }

        kv.GoBack(); // back from jumpType
    }

    delete kv;
    return true;
}

static int GetDistPredTier(float distance, int jumpType, int mode)
{
    // Only tiered jump types have thresholds (exclude Fall, Other, Invalid)
    if (jumpType < 0 || jumpType >= JUMPTYPE_COUNT - 3)
    {
        jumpType = JumpType_LongJump;
    }

    int tier = DistanceTier_None;
    while (tier + 1 < DISTANCETIER_COUNT && distance >= gF_DistPredTiers[jumpType][mode][tier + 1])
    {
        tier++;
    }
    return tier;
}

void OnGameFrame_Element_DistPred(int client, int target)
{
    int mode = DistPredMode.GetInt(client);
    bool showDistance = mode == DistPredMode_Distance || (mode == DistPredMode_DistanceSlideEnergy && !IsSlideEnergyActive(target));
    int edgeMode = DistPredEdge.GetInt(client);
    bool showJB = DistPredJB.GetBool(client);
    if (!showDistance && edgeMode == EdgeMode_None && !showJB)
    {
        return;
    }

    if (showJB)
    {
        WatchJBTiming(target);
    }
    if (edgeMode != EdgeMode_None || showJB)
    {
        DrawEdge(client, target, edgeMode, showJB);
    }

    bool onGround = gB_GotBotInfo[target] ? gH_BotInfo[target].OnGround : Movement_GetOnGround(target);
    if (onGround)
    {
        return;
    }

    float totalDistance;
    if (!showDistance || !GetPredictedDistance(target, totalDistance))
    {
        return;
    }

    int rgb[3];
    if (DistPredTierColor.GetBool(client) && gB_DistPredTiersLoaded)
    {
        int tier = GetDistPredTier(totalDistance, gI_DistPredJumpType[target], GOKZ_GetCoreOption(target, Option_Mode));
        rgb[0] = DistPredTierRGB[tier][0];
        rgb[1] = DistPredTierRGB[tier][1];
        rgb[2] = DistPredTierRGB[tier][2];
    }
    else
    {
        DistPredColor.GetRGB(client, rgb);
    }

    float xy[2];
    DistPredPosition.GetXY(client, xy);

    SetHudTextParams(xy[0], xy[1], GetTextHoldTimeMHUD(client), rgb[0], rgb[1], rgb[2], 255, _, _, 0.0, 0.0);
    ShowSyncHudText(client, DistPredHudSync, "%.1f", totalDistance);
}

static void DrawEdge(int client, int target, int edgeMode, bool showJB)
{
    // Not cut short by the next jump, so a bhop still shows its landing.
    bool held = gF_LandingTime[target] > 0.0 && GetEngineTime() - gF_LandingTime[target] <= EDGE_HOLD_TIME;
    bool showEdge = edgeMode != EdgeMode_None && (gB_DidTakeoff[target] || held);

    char buffer[96];
    if (showEdge && edgeMode != EdgeMode_Landing && gF_TakeoffEdge[target] >= 0.0)
    {
        FormatEx(buffer, sizeof(buffer), "Edge %.2f", gF_TakeoffEdge[target]);
        // A bhop's takeoff is its landing.
        if (gI_DistPredJumpType[target] == JumpType_LongJump && gI_TakeoffEdgeTicks[target] >= 0)
        {
            Format(buffer, sizeof(buffer), "%s | %dt", buffer, gI_TakeoffEdgeTicks[target]);
        }
    }
    if (showEdge && held && edgeMode != EdgeMode_Takeoff && gF_LandingEdge[target] >= 0.0)
    {
        Format(buffer, sizeof(buffer), "%s%sLand %.2f", buffer, buffer[0] ? "\n" : "", gF_LandingEdge[target]);
    }
    if (showJB && gF_JBTime[target] > 0.0 && GetEngineTime() - gF_JBTime[target] <= EDGE_HOLD_TIME)
    {
        Format(buffer, sizeof(buffer), "%s%sJB %s%dt%s", buffer, buffer[0] ? "\n" : "",
            gI_JBOffset[target] > 0 ? "+" : "", gI_JBOffset[target], gB_JBNoWindow[target] ? " (no window)" : "");
    }
    if (!buffer[0])
    {
        return;
    }

    int rgb[3];
    DistPredEdgeColor.GetRGB(client, rgb);
    float xy[2];
    DistPredEdgePosition.GetXY(client, xy);

    SetHudTextParams(xy[0], xy[1], GetTextHoldTimeMHUD(client), rgb[0], rgb[1], rgb[2], 255, _, _, 0.0, 0.0);
    ShowSyncHudText(client, EdgeHudSync, "%s", buffer);
}

// Once per target and tick: every spectator draws the same one, and a ladder jump's prediction traces.
static bool GetPredictedDistance(int target, float &distance)
{
    static int lastTick[MAXPLAYERS + 1];
    static bool lastValid[MAXPLAYERS + 1];
    static float lastDistance[MAXPLAYERS + 1];

    int tick = GetGameTickCount();
    if (lastTick[target] != tick)
    {
        lastTick[target] = tick;
        lastValid[target] = PredictDistance(target, lastDistance[target]);
    }
    distance = lastDistance[target];
    return lastValid[target];
}

static bool PredictDistance(int target, float &distance)
{
    bool ducked = GetEntProp(target, Prop_Send, "m_bDucked") != 0;
    float origin[3], velocity[3], landing[3];
    Movement_GetOrigin(target, origin);
    Movement_GetVelocity(target, velocity);

    if (gB_LadderTakeoff[target])
    {
        if (!PredictLandingTraced(target, origin, velocity, ducked, GetPlayerGravity(target), landing))
        {
            return false;
        }
    }
    else
    {
        // KZ players duck before landing, which lifts the feet 9u in the air.
        float floorZ = gF_JumpFloorZ[target] - (ducked ? 0.0 : 9.0);
        if (!gB_HasJumpFloor[target] || !PredictLanding(origin, velocity, floorZ, GetPlayerGravity(target), landing))
        {
            return false;
        }
    }

    // Jumpstats adds the hull's width except on ladder jumps.
    float dx = landing[0] - gF_JumpStartOrigin[target][0];
    float dy = landing[1] - gF_JumpStartOrigin[target][1];
    distance = SquareRoot(dx * dx + dy * dy) + (gI_DistPredJumpType[target] == JumpType_LadderJump ? 0.0 : 32.0);
    return true;
}
