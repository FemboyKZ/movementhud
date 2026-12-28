// The longest values make 288 bytes of JSON. A console command holds 512 characters.
#define PREFERENCES_JSON_SIZE 384
#define PREFERENCES_CODE_SIZE 512
#define MAX_PREFERENCES_IN_CODE 64

static int CurrentRevision = 4;
static ArrayList PreferencesInCode;

void OnPluginStart_PreferencesCode()
{
    PreferencesInCode = new ArrayList();

    /*
        This is the order that the preferences are going to be serialized.
        The preference code format expects preference values to be sequential.
        The order of preferences are VERY important to maintain backwards compat.
    */
    PreferencesInCode.Push(SpeedMode);
    PreferencesInCode.Push(SpeedPosition);
    PreferencesInCode.Push(SpeedNormalColor);
    PreferencesInCode.Push(SpeedPerfColor);
    PreferencesInCode.Push(KeysMode);
    PreferencesInCode.Push(KeysPosition);
    PreferencesInCode.Push(KeysNormalColor);
    PreferencesInCode.Push(KeysOverlapColor);
    PreferencesInCode.Push(KeysMouseDirection);

    // Revision 3
    PreferencesInCode.Push(SpeedTakeoff);
    PreferencesInCode.Push(SpeedColorBySpeed);
    PreferencesInCode.Push(KeysColorBySpeed);
    PreferencesInCode.Push(IndicatorsColor);
    PreferencesInCode.Push(IndicatorsPosition);
    PreferencesInCode.Push(IndicatorsJBEnabled);
    PreferencesInCode.Push(IndicatorsCJEnabled);
    PreferencesInCode.Push(IndicatorsPBEnabled);

    // zer0.k's Revision
    // Be careful, this might break...
    PreferencesInCode.Push(SpeedRounding);
    PreferencesInCode.Push(SpeedGainColor);
    PreferencesInCode.Push(SpeedLossColor);
    PreferencesInCode.Push(IndicatorsFTGEnabled);

    PreferencesInCode.Push(KeysGainColor);
    PreferencesInCode.Push(KeysLossColor);

    PreferencesInCode.Push(IndicatorsMode);

    // dots revision
    PreferencesInCode.Push(IndicatorsJBColor);
    PreferencesInCode.Push(DisableInFreeCamera);
    PreferencesInCode.Push(SpeedJBColor);
    PreferencesInCode.Push(IndicatorsPBColor);

    PreferencesInCode.Push(DistPredTierColor);

    // Revision 4
    PreferencesInCode.Push(KeysSpaceMode);
    PreferencesInCode.Push(UpdateSpeed);
    PreferencesInCode.Push(IndicatorsMJEnabled);
    PreferencesInCode.Push(IndicatorsEBEnabled);
    PreferencesInCode.Push(IndicatorsPXEnabled);
    PreferencesInCode.Push(IndicatorsTBEnabled);
    PreferencesInCode.Push(IndicatorsHBEnabled);
    PreferencesInCode.Push(IndicatorsCrouchEnabled);
    PreferencesInCode.Push(IndicatorsAbbreviations);
    PreferencesInCode.Push(DistPredMode);
    PreferencesInCode.Push(DistPredPosition);
    PreferencesInCode.Push(DistPredColor);
    PreferencesInCode.Push(DistPredEdge);
    PreferencesInCode.Push(DistPredEdgePosition);
    PreferencesInCode.Push(DistPredEdgeColor);
    PreferencesInCode.Push(DistPredJB);
}

void GeneratePreferencesCode(int client, char[] buffer, int maxlength)
{
    // As an array, the longest values don't fit a console command.
    char data[PREFERENCES_JSON_SIZE];

    for (int i = 0; i < PreferencesInCode.Length; i++)
    {
        MHudPreference preference = PreferencesInCode.Get(i);

        char value[MHUD_MAX_VALUE];
        preference.GetValue(client, value);

        Format(data, sizeof(data), "%s%s%s", data, i ? "," : "", value);
    }

    JSON_Object hObj = new JSON_Object();
    hObj.SetInt("rev", CurrentRevision);
    hObj.SetString("data", data);

    char json[PREFERENCES_JSON_SIZE];
    hObj.Encode(json, sizeof(json));

    EncodeBase64(buffer, maxlength, json);
    json_cleanup_and_delete(hObj);
}

bool LoadFromPreferencesCode(int client, const char[] code)
{
    char json[PREFERENCES_JSON_SIZE];
    DecodeBase64(json, sizeof(json), code);

    JSON_Object hObj = json_decode(json);
    if (hObj == null)
    {
        return false;
    }

    int revision = hObj.GetInt("rev");
    if (revision <= 0 || revision > CurrentRevision)
    {
        json_cleanup_and_delete(hObj);
        return false;
    }

    char values[MAX_PREFERENCES_IN_CODE][MHUD_MAX_VALUE];
    int count = ReadCodeValues(hObj, revision, values);
    json_cleanup_and_delete(hObj);

    for (int i = 0; i < count && i < PreferencesInCode.Length; i++)
    {
        MHudPreference preference = PreferencesInCode.Get(i);

        if (revision <= 2)
        {
            TransformOldPosition(preference, values[i]);
        }

        preference.SetValue(client, values[i]);
    }

    return count > 0;
}

static int ReadCodeValues(JSON_Object hObj, int revision, char values[MAX_PREFERENCES_IN_CODE][MHUD_MAX_VALUE])
{
    if (revision >= 4)
    {
        char data[PREFERENCES_JSON_SIZE];
        return hObj.GetString("data", data, sizeof(data))
            ? ExplodeString(data, ",", values, sizeof(values), sizeof(values[]))
            : 0;
    }

    JSON_Array hData = view_as<JSON_Array>(hObj.GetObject("data"));
    if (hData == null)
    {
        return 0;
    }

    int count = MHud_ClampInt(hData.Length, 0, sizeof(values));
    for (int i = 0; i < count; i++)
    {
        if (!hData.GetString(i, values[i], sizeof(values[])))
        {
            return 0;
        }
    }
    return count;
}

/*
    Backwards compat helper for older preference codes.
    Transforms a position preference from older format, examples:
        "-1.0 -1.0" into "-1 -1"
        "0.33 0.25" into "333 250"
        "0.75 0.10" into "750 100"
        "1.00 -1.0" into "1000 -1"
*/
static void TransformOldPosition(MHudPreference preference, char buffer[MHUD_MAX_VALUE])
{
    if (preference == KeysPosition || preference == SpeedPosition)
    {
        char entries[2][6];
        ExplodeString(buffer, " ", entries, sizeof(entries), sizeof(entries[]));

        float x = StringToFloat(entries[0]);
        float y = StringToFloat(entries[1]);

        int xAsInt = MHud_CloseEnough(x, -1.0) ? -1 : RoundFloat(x * 1000);
        int yAsInt = MHud_CloseEnough(y, -1.0) ? -1 : RoundFloat(y * 1000);

        Format(buffer, sizeof(buffer), "%d %d", xAsInt, yAsInt);
    }
}
