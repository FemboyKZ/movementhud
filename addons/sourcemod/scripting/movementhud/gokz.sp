public void MHud_OnPreferenceValueSet(int client, char id[MHUD_MAX_ID], char value[MHUD_MAX_VALUE])
{
    if (StrEqual(id, "keys_mode") && StringToInt(value) != KeysMode_None)
    {
        GOKZ_SetOption(client, gC_HUDOptionNames[HUDOption_ShowKeys], ShowKeys_Disabled);
    }

    if (StrEqual(id, "speed_mode") && StringToInt(value) != SpeedMode_None)
    {
        GOKZ_SetOption(client, gC_HUDOptionNames[HUDOption_SpeedText], SpeedText_Disabled);
    }
}
