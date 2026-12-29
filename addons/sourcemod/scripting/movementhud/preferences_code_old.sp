#define JB_COLOR_SETTING 24

// Codes from before the compact format: base64 of the JSON {"rev":N,"data":[...]}, the values in a fixed order.
bool ReadOldCode(const char[] code, char values[sizeof(CodeSettings)][MHUD_MAX_VALUE])
{
    char json[256];
    DecodeBase64(json, sizeof(json), code);

    JSON_Object obj = json_decode(json);
    if (obj == null)
    {
        // The old exporters and the client console cut long codes.
        int lastComma = FindCharInString(json, ',', true);
        if (lastComma != -1)
        {
            strcopy(json[lastComma], sizeof(json) - lastComma, "]}");
            obj = json_decode(json);
        }
    }

    if (obj == null)
    {
        return false;
    }

    bool read = ReadOldValues(obj, values);
    json_cleanup_and_delete(obj);
    return read;
}

static bool ReadOldValues(JSON_Object obj, char values[sizeof(CodeSettings)][MHUD_MAX_VALUE])
{
    int revision = obj.GetInt("rev");
    JSON_Array data = view_as<JSON_Array>(obj.GetObject("data"));
    if (revision < 1 || revision > 4 || data == null)
    {
        return false;
    }

    // The AXE fork's revision 4 has a setting at 28 that this plugin doesn't.
    int count = MHud_ClampInt(data.Length, 0, revision == 4 ? 28 : 29);

    // The forks agree on the order of everything but the JB indicator color.
    // AXE and FKZ before 3.0.12 have it at 13, later FKZ at 24.
    int jbColorIndex = IsColor(data, 13) ? 13 : IsColor(data, 24) ? 24 : -1;

    int next = 0;
    for (int i = 0; i < count; i++)
    {
        char value[MHUD_MAX_VALUE];
        if (!data.GetString(i, value, sizeof(value)))
        {
            return false;
        }

        if (next == JB_COLOR_SETTING)
        {
            next++;
        }

        int setting = i == jbColorIndex ? JB_COLOR_SETTING : next++;
        if (revision <= 2 && CountParts(value) == 2)
        {
            TransformOldPosition(value);
        }
        values[setting] = value;
    }

    return true;
}

static bool IsColor(JSON_Array data, int index)
{
    char value[MHUD_MAX_VALUE];
    return data.GetString(index, value, sizeof(value)) && CountParts(value) == 3;
}

/*
    Transforms a position preference from older format, examples:
        "-1.0 -1.0" into "-1 -1"
        "0.33 0.25" into "333 250"
        "0.75 0.10" into "750 100"
        "1.00 -1.0" into "1000 -1"
*/
static void TransformOldPosition(char buffer[MHUD_MAX_VALUE])
{
    char entries[2][6];
    ExplodeString(buffer, " ", entries, sizeof(entries), sizeof(entries[]));

    float x = StringToFloat(entries[0]);
    float y = StringToFloat(entries[1]);

    int xAsInt = MHud_CloseEnough(x, -1.0) ? -1 : RoundFloat(x * 1000);
    int yAsInt = MHud_CloseEnough(y, -1.0) ? -1 : RoundFloat(y * 1000);

    Format(buffer, sizeof(buffer), "%d %d", xAsInt, yAsInt);
}
