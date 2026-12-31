static Handle HudSync;

MHudEnumPreference KeysMode;
MHudXYPreference KeysPosition;
MHudRGBPreference KeysNormalColor;
MHudRGBPreference KeysOverlapColor;
MHudEnumPreference KeysMouseDirection;
MHudEnumPreference KeysColorBySpeed;
MHudEnumPreference KeysSpaceMode;
MHudRGBPreference KeysGainColor;
MHudRGBPreference KeysLossColor;

static const char Modes[KeysMode_COUNT][] =
{
	"Disabled",
	"Blanks as underscores",
	"Blanks invisible"
};

static const char SpacingModes[KeysSpaceMode_COUNT][] =
{
	"1080p FS",
	"1440p resized",
	"1440p native",
	"Legacy"
};

static const char KeysStyle[KeysMouseStyle_COUNT][] =
{
	"Disabled",
	"Style 1",
	"Style 2"
};

void OnPluginStart_Elements_Mode_Keys()
{
	KeysMode = new MHudEnumPreference("keys_mode", "Keys - Mode", Modes, sizeof(Modes) - 1, KeysMode_None);
	KeysPosition = new MHudXYPreference("keys_position", "Keys - Position", -1, 800);
}

void OnPluginStart_Elements_Other_Keys()
{
	HudSync = CreateHudSynchronizer();

	KeysSpaceMode = new MHudEnumPreference("keys_spacing_mode", "Keys - Spacing Mode", SpacingModes, sizeof(SpacingModes) - 1, KeysSpaceMode_NativeHD);
	KeysMouseDirection = new MHudEnumPreference("keys_mouse_direction", "Keys - Mouse Direction", KeysStyle, sizeof(KeysStyle) - 1, KeysMouseStyle_Disabled);
	KeysColorBySpeed = new MHudEnumPreference("keys_color_by_speed", "Keys - Color by Speed", SpeedKeyColors, sizeof(SpeedKeyColors) - 1, SpeedKeyColor_None);
	KeysNormalColor = new MHudRGBPreference("keys_color_normal", "Keys - Normal Color", 255, 255, 255);
	KeysOverlapColor = new MHudRGBPreference("keys_color_overlap", "Keys - Overlap Color", 255, 0, 0);
	KeysGainColor = new MHudRGBPreference("keys_color_gain", "Keys - Gain Color", 0, 255, 0);
	KeysLossColor = new MHudRGBPreference("keys_color_loss", "Keys - Loss Color", 255, 0, 0);
}

void OnGameFrame_Element_Keys(int client, int target)
{
	int mode = KeysMode.GetInt(client);
	if (mode == KeysMode_None)
	{
		return;
	}

	int buttons = gI_Buttons[target];
	bool showJump = JumpedRecently(target);
	int colorBySpeed = KeysColorBySpeed.GetInt(client);
	int spaceMode = KeysSpaceMode.GetInt(client);

	float xy[2];
	KeysPosition.GetXY(client, xy);

	int rgb[3];
	if (colorBySpeed == SpeedKeyColor_Speed)
	{
		GetColorBySpeed(gF_CurrentSpeed[target], rgb);
	}
	else
	{
		MHudRGBPreference colorPreference = DidButtonsOverlap(buttons)
			? KeysOverlapColor
			: KeysNormalColor;

		colorPreference.GetRGB(client, rgb);
		ApplyGainColor(client, target, colorBySpeed, KeysGainColor, KeysLossColor, rgb);
	}

	Call_OnDrawKeys(client, xy, rgb);
	SetHudTextParams(xy[0], xy[1], GetTextHoldTimeMHUD(client), rgb[0], rgb[1], rgb[2], 255, _, _, 0.0, 0.0);

	int mouseX = gI_MouseX[target];
	bool legacy = spaceMode == KeysSpaceMode_Legacy;
	switch (KeysMouseDirection.GetInt(client))
	{
		case KeysMouseStyle_Disabled:
		{
			ShowSyncHudText(client, HudSync, legacy ? "%s  %s  %s\n%s  %s  %s" : "%s%s%s\n%s%s%s",
				GetKeyString(Char_Crouch, mode, spaceMode, !!(buttons & IN_DUCK)),
				GetKeyString(Char_W, mode, spaceMode, !!(buttons & IN_FORWARD)),
				GetKeyString(Char_Jump, mode, spaceMode, showJump),
				GetKeyString(Char_A, mode, spaceMode, !!(buttons & IN_MOVELEFT)),
				GetKeyString(Char_S, mode, spaceMode, !!(buttons & IN_BACK)),
				GetKeyString(Char_D, mode, spaceMode, !!(buttons & IN_MOVERIGHT))
			);
		}
		case KeysMouseStyle_Side:
		{
			ShowSyncHudText(client, HudSync, legacy ? "%s  %s  %s\n%s %s  %s  %s %s" : "%s%s%s\n%s%s%s%s%s",
				GetKeyString(Char_Crouch, mode, spaceMode, !!(buttons & IN_DUCK)),
				GetKeyString(Char_W, mode, spaceMode, !!(buttons & IN_FORWARD)),
				GetKeyString(Char_Jump, mode, spaceMode, showJump),
				GetKeyString(Char_ArrLeft, mode, spaceMode, mouseX < 0),
				GetKeyString(Char_A, mode, spaceMode, !!(buttons & IN_MOVELEFT)),
				GetKeyString(Char_S, mode, spaceMode, !!(buttons & IN_BACK)),
				GetKeyString(Char_D, mode, spaceMode, !!(buttons & IN_MOVERIGHT)),
				GetKeyString(Char_ArrRight, mode, spaceMode, mouseX > 0)
			);
		}
		case KeysMouseStyle_Line:
		{
			ShowSyncHudText(client, HudSync, legacy ? "%s  %s  %s\n%s  %s  %s\n%s  %s  %s" : "%s%s%s\n%s%s%s\n%s%s%s",
				GetKeyString(Char_Crouch, mode, spaceMode, !!(buttons & IN_DUCK)),
				GetKeyString(Char_W, mode, spaceMode, !!(buttons & IN_FORWARD)),
				GetKeyString(Char_Jump, mode, spaceMode, showJump),
				GetKeyString(Char_ArrLeft, mode, spaceMode, mouseX < 0),
				GetKeyString(Char_Jump, KeysMode_NoBlanks, spaceMode, false), // Key doesn't matter.
				GetKeyString(Char_ArrRight, mode, spaceMode, mouseX > 0),
				GetKeyString(Char_A, mode, spaceMode, !!(buttons & IN_MOVELEFT)),
				GetKeyString(Char_S, mode, spaceMode, !!(buttons & IN_BACK)),
				GetKeyString(Char_D, mode, spaceMode, !!(buttons & IN_MOVERIGHT))
			);
		}
	}
}

// Whitespace char size (1440p)
// | |-> 14
// | |-> 15
// | |-> 18
// | |-> 20
// | |-> 22
// | |-> 28
// | |-> 30
// | |-> 31
// | |-> 54

static char[] GetKeyString(int charID, int keysMode, int spaceMode, bool pressed)
{
	// [spaceMode][charID], then the invisible blank and the underscore.
	static const char strings[][][] =
	{
		// 1080p native
		{ " W ", "  A  ", "  S  ", "  D  ", "  C  ", "  J  ", "  ← ", " →  ", "     ", "  —  " },
		// 1080p from 1440p
		{ " W ", "  A  ", "  S  ", "  D  ", "  C  ", "  J  ", "  ← ", " →  ", "     ", "  —  " },
		// 1440p
		{ " W ", " A ", "  S  ", "  D ", "  C  ", "  J  ", "  ← ", " →  ", "      ", " — " },
		// Legacy, spaced by the caller
		{ "W", "A", "S", "D", "C", "J", "←", "→", "  ", "—" }
	};

	char retString[20];
	int index = pressed ? charID : (keysMode == KeysMode_Underscores ? Char_COUNT + 1 : Char_COUNT);
	strcopy(retString, sizeof(retString), strings[spaceMode][index]);
	return retString;
}

static bool DidButtonsOverlap(int buttons)
{
	return buttons & (IN_FORWARD | IN_BACK) == (IN_FORWARD | IN_BACK)
		|| buttons & (IN_MOVELEFT | IN_MOVERIGHT) == (IN_MOVELEFT | IN_MOVERIGHT);
}
