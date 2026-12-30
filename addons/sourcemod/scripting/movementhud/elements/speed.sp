static Handle HudSync;

MHudEnumPreference SpeedMode;
MHudXYPreference SpeedPosition;
MHudRGBPreference SpeedNormalColor;
MHudRGBPreference SpeedPerfColor;
MHudEnumPreference SpeedTakeoff;
MHudEnumPreference SpeedColorBySpeed;
MHudEnumPreference SpeedRounding;
MHudRGBPreference SpeedGainColor;
MHudRGBPreference SpeedLossColor;
MHudRGBPreference SpeedJBColor;
MHudBoolPreference SpeedDeadStrafe;
MHudRGBPreference SpeedDeadStrafeColor;

static const char Modes[SpeedMode_COUNT][] =
{
    "Disabled",
    "As decimal",
    "As whole number"
};

static const char Roundings[Round_COUNT][] =
{
    "Round down",
    "Round to nearest",
    "Round up"
};

static const char Takeoff[Takeoff_COUNT][] =
{
    "Disabled",
    "Jumps only",
    "Enabled"
};

void OnPluginStart_Elements_Mode_Speed()
{
    SpeedMode = new MHudEnumPreference("speed_mode", "Speed - Mode", Modes, sizeof(Modes) - 1, SpeedMode_None);
    SpeedPosition = new MHudXYPreference("speed_position", "Speed - Position", -1, 725);
}

void OnPluginStart_Elements_Other_Speed()
{
    HudSync = CreateHudSynchronizer();

    SpeedRounding = new MHudEnumPreference("speed_rounding", "Speed - Rounding", Roundings, sizeof(Roundings) - 1, Round_Down);
    SpeedTakeoff = new MHudEnumPreference("speed_takeoff", "Speed - Show Takeoff", Takeoff, sizeof(Takeoff) - 1, Takeoff_Jump);
    SpeedColorBySpeed = new MHudEnumPreference("speed_color_by_speed", "Speed - Color by Speed", SpeedKeyColors, sizeof(SpeedKeyColors) - 1, SpeedKeyColor_None);
    SpeedNormalColor = new MHudRGBPreference("speed_color_normal", "Speed - Normal Color", 255, 255, 255);
    SpeedPerfColor = new MHudRGBPreference("speed_color_perf", "Speed - Perfect Bhop Color", 0, 255, 0);
    SpeedGainColor = new MHudRGBPreference("speed_color_gain", "Speed - Gain Color", 0, 255, 0);
    SpeedLossColor = new MHudRGBPreference("speed_color_loss", "Speed - Loss Color", 255, 0, 0);
    SpeedJBColor = new MHudRGBPreference("speed_color_jb", "Speed - Jump Bug Color", 0, 255, 0);
    SpeedDeadStrafe = new MHudBoolPreference("speed_deadstrafe", "Speed - Show Dead Strafe", false);
    SpeedDeadStrafeColor = new MHudRGBPreference("speed_color_deadstrafe", "Speed - Dead Strafe Color", 255, 32, 32);
}

void OnGameFrame_Element_Speed(int client, int target)
{
    int mode = SpeedMode.GetInt(client);
    if (mode == SpeedMode_None)
    {
        return;
    }
    int rounding = SpeedRounding.GetInt(client);
    float speed = gF_CurrentSpeed[target];
    
    int showTakeoff = SpeedTakeoff.GetInt(client);
    bool drawTakeoff = gB_DidTakeoff[target] && (showTakeoff == Takeoff_All || (showTakeoff == Takeoff_Jump && gB_DidJump[target]));
    int colorBySpeed = SpeedColorBySpeed.GetInt(client);

    float xy[2];
    SpeedPosition.GetXY(client, xy);

    int rgb[3];
    if (colorBySpeed == SpeedKeyColor_Speed)
    {
        GetColorBySpeed(speed, rgb);
    }
    else
    {
        bool perf = gB_GotBotInfo[target]
            ? gH_BotInfo[target].HitPerf && !gH_BotInfo[target].OnGround
            : gB_DidPerf[target];
        MHudRGBPreference colorPreference = perf
            ? SpeedPerfColor
            : SpeedNormalColor;

        colorPreference.GetRGB(client, rgb);
        ApplyGainColor(client, target, colorBySpeed, SpeedGainColor, SpeedLossColor, rgb);
    }

    if (gB_DidJumpBug[target])
    {
        SpeedJBColor.GetRGB(client, rgb);
    }

    if (IsDeadStrafing(target) && SpeedDeadStrafe.GetBool(client))
    {
        SpeedDeadStrafeColor.GetRGB(client, rgb);
    }

    Call_OnDrawSpeed(client, xy, rgb);
    
    SetHudTextParams(xy[0], xy[1], GetTextHoldTimeMHUD(client), rgb[0], rgb[1], rgb[2], 255, _, _, 0.0, 0.0);

    if (mode == SpeedMode_Float)
    {
        if (drawTakeoff)
        {
            ShowSyncHudText(client, HudSync, "%.2f\n(%.2f)", speed, gF_TakeoffSpeed[target]);
        }
        else
        {
            ShowSyncHudText(client, HudSync, "%.2f", speed);
        }
    }
    else
    {
        if (drawTakeoff)
        {
            ShowSyncHudText(client, HudSync, "%d\n(%d)", RoundSpeed(speed, rounding), RoundSpeed(gF_TakeoffSpeed[target], rounding));
        }
        else
        {
            ShowSyncHudText(client, HudSync, "%d", RoundSpeed(speed, rounding));
        }
    }
}

static int RoundSpeed(float speed, int rounding)
{
    if (rounding == Round_Nearest)
    {
        return RoundToNearest(speed);
    }
    if (rounding == Round_Up)
    {
        return RoundToCeil(speed);
    }

    // Prevent speed flickering
    int rounded = RoundToFloor(speed);
    return speed - rounded >= 0.999 ? rounded + 1 : rounded;
}
