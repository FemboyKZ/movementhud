Handle g_IndicatorsHudSync;

#define INDICATORS_DECAY 0.5

MHudBoolPreference IndicatorsMode;
MHudRGBPreference IndicatorsColor;
MHudRGBPreference IndicatorsJBColor;
MHudRGBPreference IndicatorsPBColor;
MHudXYPreference IndicatorsPosition;

MHudEnumPreference IndicatorsJBEnabled;
MHudBoolPreference IndicatorsCJEnabled;
MHudBoolPreference IndicatorsMJEnabled;
MHudBoolPreference IndicatorsPBEnabled;
MHudBoolPreference IndicatorsEBEnabled;
MHudBoolPreference IndicatorsPXEnabled;
MHudBoolPreference IndicatorsTBEnabled;
MHudBoolPreference IndicatorsHBEnabled;
MHudBoolPreference IndicatorsDSEnabled;
MHudBoolPreference IndicatorsSTEnabled;

MHudBoolPreference IndicatorsAbbreviations;

MHudBoolPreference IndicatorsFTGEnabled;
MHudBoolPreference IndicatorsCrouchEnabled;
MHudEnumPreference IndicatorsRelease;
MHudBoolPreference IndicatorsLag;

static const char JumpBugModes[JumpBugMode_COUNT][] =
{
    "Disabled",
    "Enabled",
    "With timing"
};

static const char ReleaseModes[ReleaseMode_COUNT][] =
{
    "Disabled",
    "Early and late",
    "Always"
};

static float LastLowStaminaTime[MAXPLAYERS + 1];

void OnPluginStart_Elements_Mode_Indicators()
{
    IndicatorsMode = new MHudBoolPreference("indicators_mode", "Indicators - Mode", true);
    IndicatorsPosition = new MHudXYPreference("indicators_position", "Indicators - Position", 550, 725);
}

void OnPluginStart_Elements_Other_Indicators()
{
    g_IndicatorsHudSync = CreateHudSynchronizer();

    IndicatorsJBEnabled = new MHudEnumPreference("indicators_jb_enabled", "Indicators - Jump Bug", JumpBugModes, sizeof(JumpBugModes) - 1, JumpBugMode_None);
    IndicatorsCJEnabled = new MHudBoolPreference("indicators_cj_enabled", "Indicators - Crouch Jump", false);
    IndicatorsMJEnabled = new MHudBoolPreference("indicators_mj_enabled", "Indicators - Mini Jump", false);
    IndicatorsPBEnabled = new MHudBoolPreference("indicators_pb_enabled", "Indicators - Perfect Bhop", false);
    IndicatorsEBEnabled = new MHudBoolPreference("indicators_eb_enabled", "Indicators - Edge Bug", false);
    IndicatorsPXEnabled = new MHudBoolPreference("indicators_px_enabled", "Indicators - Pixel Surf", false);
    IndicatorsTBEnabled = new MHudBoolPreference("indicators_tb_enabled", "Indicators - Texture Bug", false);
    IndicatorsHBEnabled = new MHudBoolPreference("indicators_hb_enabled", "Indicators - Head Bounce", false);
    IndicatorsDSEnabled = new MHudBoolPreference("indicators_ds_enabled", "Indicators - Dead Strafe", false);
    IndicatorsSTEnabled = new MHudBoolPreference("indicators_st_enabled", "Indicators - Stamina", false);
    IndicatorsFTGEnabled = new MHudBoolPreference("indicators_ftg", "Indicators - First Tick Gain", false);
    IndicatorsCrouchEnabled = new MHudBoolPreference("indicators_crouch", "Indicators - Crouch Status", false);
    IndicatorsRelease = new MHudEnumPreference("indicators_release", "Indicators - W Release", ReleaseModes, sizeof(ReleaseModes) - 1, ReleaseMode_None);
    IndicatorsLag = new MHudBoolPreference("indicators_lag", "Indicators - Ladder Glide Grab Timing", false);
    IndicatorsAbbreviations = new MHudBoolPreference("indicators_abbrs", "Indicators - Abbreviations", true);
    IndicatorsColor = new MHudRGBPreference("indicators_color", "Indicators - Color", 0, 255, 0);
    IndicatorsJBColor = new MHudRGBPreference("indicators_jb_color", "Indicators - Jump Bug Color", 0, 255, 0);
    IndicatorsPBColor = new MHudRGBPreference("indicators_pb_color", "Indicators - Perfect Bhop Color", 0, 255, 0);
}

void OnGameFrame_Element_Indicators(int client, int target)
{
    if (!IndicatorsMode.GetBool(client))
    {
        return;
    }

    int jumpBugMode = IndicatorsJBEnabled.GetInt(client);
    if (jumpBugMode == JumpBugMode_Timing)
    {
        WatchJBTiming(target);
    }

    // State first, preference reads are the slow part.
    bool drawJB = gB_DidJumpBug[target] && jumpBugMode != JumpBugMode_None;
    bool drawJBMiss = !drawJB && jumpBugMode == JumpBugMode_Timing && IsJBMissActive(target);
    // Unknown until the usercmd after the jump.
    bool drawCJ = gB_DidCrouchJump[target] && !gB_PendingDuckJump[target] && !gB_DidMiniJump[target] && IndicatorsCJEnabled.GetBool(client);
    bool drawMJ = gB_DidMiniJump[target] && IndicatorsMJEnabled.GetBool(client);
    bool drawPB = gB_DidPerf[target] && IndicatorsPBEnabled.GetBool(client);
    bool ebActive = gB_DidEdgeBug[target] || (GetEngineTime() - gF_LastEdgeBugTime[target] <= INDICATORS_DECAY);
    bool drawEB = ebActive && IndicatorsEBEnabled.GetBool(client);
    bool drawPX = gB_DidPixelSurf[target] && IndicatorsPXEnabled.GetBool(client);
    bool tbActive = gB_DidTextureBug[target] || (GetEngineTime() - gF_LastTextureBugTime[target] <= INDICATORS_DECAY);
    bool drawTB = tbActive && IndicatorsTBEnabled.GetBool(client);
    bool hbActive = gB_DidHeadBounce[target] || (GetEngineTime() - gF_LastHeadBounceTime[target] <= INDICATORS_DECAY);
    bool drawHB = hbActive && IndicatorsHBEnabled.GetBool(client);
    bool drawDS = IsDeadStrafing(target) && IndicatorsDSEnabled.GetBool(client);
    int jumpHeight = GetJumpHeightPercent(target);
    if (jumpHeight < 100)
    {
        LastLowStaminaTime[target] = GetEngineTime();
    }
    bool stActive = GetEngineTime() - LastLowStaminaTime[target] <= INDICATORS_DECAY;
    bool drawST = stActive && !gB_GotBotInfo[target] && GOKZ_GetCoreOption(target, Option_Mode) == Mode_Vanilla
        && IndicatorsSTEnabled.GetBool(client);
    bool drawFTG = gB_FirstTickGain[target] && IndicatorsFTGEnabled.GetBool(client);
    bool isCrouched = (GetEntityFlags(target) & FL_DUCKING == FL_DUCKING);
    bool isInAir = !(GetEntityFlags(target) & FL_ONGROUND == FL_ONGROUND);
    bool drawCrouch = isCrouched && isInAir && IndicatorsCrouchEnabled.GetBool(client);
    bool drawRelease = IsReleaseActive(target) && !gB_GotBotInfo[target] && ShouldDrawRelease(client, gI_ReleaseTicks[target]);
    bool drawLag = IsLagActive(target) && !gB_GotBotInfo[target] && IndicatorsLag.GetBool(client);

    // Nothing enabled
    if (!drawJB && !drawJBMiss && !drawCJ && !drawMJ && !drawPB && !drawEB && !drawPX && !drawTB && !drawHB && !drawDS && !drawST && !drawFTG && !drawCrouch && !drawRelease && !drawLag)
    {
        return;
    }

    int rgb[3];
    if (drawJB)
    {
        IndicatorsJBColor.GetRGB(client, rgb);
    }
    else if (drawPB)
    {
        IndicatorsPBColor.GetRGB(client, rgb);
    }
    else
    {
        IndicatorsColor.GetRGB(client, rgb);
    }

    float xy[2];
    IndicatorsPosition.GetXY(client, xy);

    Call_OnDrawIndicators(client, xy, rgb);
    SetHudTextParams(xy[0], xy[1], GetTextHoldTimeMHUD(client), rgb[0], rgb[1], rgb[2], 255, _, _, 0.0, 0.0);

    bool useAbbr = IndicatorsAbbreviations.GetBool(client);

    char jumpBugMiss[32];
    FormatJBMiss(target, jumpBugMiss, sizeof(jumpBugMiss), useAbbr ? "JB" : "JUMPBUG");

    char stamina[16];
    FormatEx(stamina, sizeof(stamina), "%s %d%%", useAbbr ? "ST" : "STAMINA", jumpHeight);

    char release[16];
    int releaseTicks = gI_ReleaseTicks[target];
    FormatEx(release, sizeof(release), "%s %s%d", useAbbr ? "W" : "W RELEASE", releaseTicks > 0 ? "+" : "", releaseTicks);

    char lag[24];
    int lagTicks = gI_LagTicks[target];
    FormatEx(lag, sizeof(lag), "%s %s%d", useAbbr ? "LAG" : "LADDER GLIDE", lagTicks > 0 ? "+" : "", lagTicks);

    char buffer[192];
    AppendIndicator(buffer, sizeof(buffer), drawJB, useAbbr ? "JB" : "JUMPBUG");
    AppendIndicator(buffer, sizeof(buffer), drawJBMiss, jumpBugMiss);
    AppendIndicator(buffer, sizeof(buffer), drawCJ, useAbbr ? "CJ" : "CROUCH JUMP");
    AppendIndicator(buffer, sizeof(buffer), drawMJ, useAbbr ? "MJ" : "MINI JUMP");
    AppendIndicator(buffer, sizeof(buffer), drawPB, useAbbr ? "PERF" : "PERFECT BHOP");
    AppendIndicator(buffer, sizeof(buffer), drawEB, useAbbr ? "EB" : "EDGE BUG");
    AppendIndicator(buffer, sizeof(buffer), drawPX, useAbbr ? "PX" : "PIXEL SURF");
    AppendIndicator(buffer, sizeof(buffer), drawTB, useAbbr ? "TB" : "TEXTURE BUG");
    AppendIndicator(buffer, sizeof(buffer), drawHB, useAbbr ? "HB" : "HEAD BOUNCE");
    AppendIndicator(buffer, sizeof(buffer), drawDS, useAbbr ? "DS" : "DEAD STRAFE");
    AppendIndicator(buffer, sizeof(buffer), drawST, stamina);
    AppendIndicator(buffer, sizeof(buffer), drawFTG, useAbbr ? "G" : "FIRST TICK GAIN");
    AppendIndicator(buffer, sizeof(buffer), drawCrouch, useAbbr ? "C" : "CROUCHED");
    AppendIndicator(buffer, sizeof(buffer), drawRelease, release);
    AppendIndicator(buffer, sizeof(buffer), drawLag, lag);
    ShowSyncHudText(client, g_IndicatorsHudSync, "%s", buffer);
}

// Stamina scales a jump's speed, and its height goes with the speed squared.
static int GetJumpHeightPercent(int client)
{
    float stamina = gB_HasJumpStamina[client] ? gF_JumpStamina[client] : GetEntPropFloat(client, Prop_Send, "m_flStamina");
    float speedFactor = FloatMax(0.0, FloatMin(1.0, 1.0 - stamina / 100.0));
    return RoundToNearest(speedFactor * speedFactor * 100.0);
}

static bool ShouldDrawRelease(int client, int ticks)
{
    int mode = IndicatorsRelease.GetInt(client);
    return mode == ReleaseMode_Always || (mode == ReleaseMode_EarlyLate && ticks != 0);
}

static void AppendIndicator(char[] buffer, int maxlength, bool draw, const char[] text)
{
    if (draw)
    {
        Format(buffer, maxlength, "%s%s\n", buffer, text);
    }
}
