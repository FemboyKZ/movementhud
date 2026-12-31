
MHudEnumPreference UpdateSpeed;
MHudBoolPreference DisableInFreeCamera;

static const char Speeds[UpdateSpeed_COUNT][] =
{
    "Fastest",
    "Fast",
    "Normal",
	"Slow",
	"Slowest"
};

char SpeedKeyColors[SpeedKeyColor_COUNT][] =
{
    "Disabled",
    "Color by current speed",
    "Color by gain (Instant)",
    "Color by gain (Average)"
};

// CS:GO's HUD text system only supports 6 channels (MAX_NETMESSAGE in hl2sdk message.cpp).
// Each CreateHudSynchronizer() claims a channel. Elements sharing a sync object will
// overwrite each other since ShowSyncHudText reuses the same channel for the same object.
// Current budget: Speed(1) + Keys(1) + Indicators(1) + DistPred(1) + Edge(1) = 5/6 channels.
// Energy uses DistPred's, since it shows in its place.
void OnPluginStart_Elements()
{
    OnPluginStart_Elements_Mode_Speed();
    OnPluginStart_Elements_Other_Speed();

    OnPluginStart_Elements_Mode_Keys();
    OnPluginStart_Elements_Other_Keys();

    OnPluginStart_Elements_Mode_Indicators();
    OnPluginStart_Elements_Other_Indicators();

    OnPluginStart_Elements_Mode_DistPred();
    OnPluginStart_Elements_Other_DistPred();
    OnPluginStart_Elements_Other_Energy();

    UpdateSpeed = new MHudEnumPreference("update_speed", "Update Speed", Speeds, sizeof(Speeds) - 1, UpdateSpeed_Fastest);
    DisableInFreeCamera = new MHudBoolPreference("disable_in_freecam", "Disable HUD in Free Camera", false);
}

bool ShouldUpdateHUD(int client)
{
    if (IsClientInFreeCamera(client) && DisableInFreeCamera.GetBool(client))
    {
        return false;
    }

    return (client + GetGameTickCount()) % (UpdateSpeed.GetInt(client) + 1) == 0;
}

float GetTextHoldTimeMHUD(int client)
{
    return GetTextHoldTime(UpdateSpeed.GetInt(client) + 1);
}

void ApplyGainColor(int client, int target, int colorMode, MHudRGBPreference gainColor, MHudRGBPreference lossColor, int rgb[3])
{
    float gain;
    if (colorMode == SpeedKeyColor_GainInstant)
    {
        gain = float(GetGainSign(gF_CurrentSpeed[target] - gF_OldSpeed[target]));
    }
    else if (colorMode == SpeedKeyColor_GainAverage)
    {
        for (int i = 0; i < MAX_TRACKED_TICKS; i++)
        {
            gain += float(GetGainSign(gF_SpeedChange[target][i])) / MAX_TRACKED_TICKS;
        }
    }

    if (gain == 0.0)
    {
        return;
    }

    int gainRGB[3];
    MHudRGBPreference preference = gain > 0.0 ? gainColor : lossColor;
    preference.GetRGB(client, gainRGB);
    ColorLerp(rgb, gainRGB, FloatAbs(gain), rgb);
}

static int GetGainSign(float speedChange)
{
    if (FloatAbs(speedChange) <= 0.1)
    {
        return 0;
    }
    return speedChange > 0.0 ? 1 : -1;
}
