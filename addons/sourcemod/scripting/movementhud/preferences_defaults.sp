static KeyValues configKv;
static bool configIsNew;

static char configPath[] = "cfg/sourcemod/movementhud-defaults.cfg";

void OnPluginStart_PreferencesDefaults()
{
	configKv = new KeyValues("MovementHUD-Defaults");
	configIsNew = !FileExists(configPath);
	configKv.ImportFromFile(configPath);
}

bool GetPreferenceDefault(char id[MHUD_MAX_ID], char value[MHUD_MAX_VALUE])
{
	if (!HasDefaultForPreferenceId(id))
	{
		return false;
	}

	configKv.GetString(id, value, sizeof(value));
	return true;
}

// ImportFromFile returns true even after a syntax error, so rewriting an existing file could lose settings.
void SetPreferenceDefault(Preference preference)
{
	if (!configIsNew || HasDefaultForPreferenceId(preference.Id))
	{
		return;
	}

	configKv.SetString(preference.Id, preference.DefaultValue);
	configKv.ExportToFile(configPath);
}

static bool HasDefaultForPreferenceId(const char id[MHUD_MAX_ID])
{
	bool exists = configKv.JumpToKey(id);
	if (!exists)
	{
		return false;
	}

	configKv.GoBack();
	return true;
}
