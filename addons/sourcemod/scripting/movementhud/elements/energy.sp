// Compared to this many ticks ago, so a bad board stays in the loss color long enough to see.
#define ENERGY_LOSS_TICKS 16
// Riding a ramp without strafing already loses about 0.2 in that time.
#define ENERGY_LOSS_MIN 1.0

#define STANDING_CENTER 36.0

MHudRGBPreference DistPredEnergyColor;
MHudRGBPreference DistPredEnergyLossColor;

static float History[MAXPLAYERS + 1][ENERGY_LOSS_TICKS];
static int HistoryIndex[MAXPLAYERS + 1];
static bool LosingEnergy[MAXPLAYERS + 1];

void OnPluginStart_Elements_Other_Energy()
{
    DistPredEnergyColor = new MHudRGBPreference("distpred_energy_color", "Distance Prediction - Energy Color", 255, 255, 255);
    DistPredEnergyLossColor = new MHudRGBPreference("distpred_energy_loss", "Distance Prediction - Energy Loss Color", 255, 0, 0);
}

void OnPlayerRunCmdPost_Energy(int client)
{
    float energy = GetEnergyHeight(client);
    int oldest = (HistoryIndex[client] + 1) % ENERGY_LOSS_TICKS;
    LosingEnergy[client] = energy < History[client][oldest] - ENERGY_LOSS_MIN;
    History[client][oldest] = energy;
    HistoryIndex[client] = oldest;
}

bool IsSlideEnergyActive(int target)
{
    return gB_Sliding[target] && !gB_GotBotInfo[target];
}

void OnGameFrame_Element_Energy(int client, int target)
{
    int mode = DistPredMode.GetInt(client);
    bool onSlides = mode == DistPredMode_DistanceSlideEnergy || mode == DistPredMode_SlideEnergy;
    if (mode != DistPredMode_Energy && !(onSlides && IsSlideEnergyActive(target)))
    {
        return;
    }

    bool onGround = gB_GotBotInfo[target] ? gH_BotInfo[target].OnGround : Movement_GetOnGround(target);
    bool grounded = onGround || GetEntityMoveType(target) == MOVETYPE_LADDER;

    float energy = GetEnergyHeight(target);
    energy -= grounded ? GetCenterZ(target) : gF_JumpStartOrigin[target][2] + STANDING_CENTER;

    int rgb[3];
    MHudRGBPreference color = LosingEnergy[target] && !grounded ? DistPredEnergyLossColor : DistPredEnergyColor;
    color.GetRGB(client, rgb);

    float xy[2];
    DistPredPosition.GetXY(client, xy);

    SetHudTextParams(xy[0], xy[1], GetTextHoldTimeMHUD(client), rgb[0], rgb[1], rgb[2], 255, _, _, 0.0, 0.0);
    ShowSyncHudText(client, DistPredHudSync, "%d", RoundToNearest(energy));
}

// The height the player would reach by turning all their speed into height.
static float GetEnergyHeight(int client)
{
    float velocity[3];
    Movement_GetVelocity(client, velocity);
    return GetCenterZ(client) + GetVectorLength(velocity, true) / (2.0 * GetPlayerGravity(client));
}

// Ducking in the air doesn't move the body's center.
static float GetCenterZ(int client)
{
    float origin[3], maxs[3];
    Movement_GetOrigin(client, origin);
    GetClientMaxs(client, maxs);
    return origin[2] + maxs[2] / 2.0;
}
