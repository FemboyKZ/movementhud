/*
    A code is base64url of bytes: the format version, then one entry per setting that differs from
    its default below. An entry is 2 bytes, a 14-bit hash of the setting's id and a 2-bit tag:
        0 or 1: the value itself
        2: the value is in 1 more byte
        3: 3 more bytes, a color's R, G and B or a position's X and Y (12 bits each, 0xFFF is -1)
    Codes don't depend on the order of this list or on which settings a server has.
*/
#define CODE_VERSION 1

// The defaults are part of the format: changing one changes what existing codes load, so they stay
// even when a setting's own default changes.
// The first 29 are also the value order of old codes, so new settings go at the end.
char CodeSettings[][][] =
{
    { "speed_mode", "0" },
    { "speed_position", "-1 725" },
    { "speed_color_normal", "255 255 255" },
    { "speed_color_perf", "0 255 0" },
    { "keys_mode", "0" },
    { "keys_position", "-1 800" },
    { "keys_color_normal", "255 255 255" },
    { "keys_color_overlap", "255 0 0" },
    { "keys_mouse_direction", "0" },
    { "speed_takeoff", "1" },
    { "speed_color_by_speed", "0" },
    { "keys_color_by_speed", "0" },
    { "indicators_color", "0 255 0" },
    { "indicators_position", "550 725" },
    { "indicators_jb_enabled", "0" },
    { "indicators_cj_enabled", "0" },
    { "indicators_pb_enabled", "0" },
    { "speed_rounding", "0" },
    { "speed_color_gain", "0 255 0" },
    { "speed_color_loss", "255 0 0" },
    { "indicators_ftg", "0" },
    { "keys_color_gain", "0 255 0" },
    { "keys_color_loss", "255 0 0" },
    { "indicators_mode", "1" },
    { "indicators_jb_color", "0 255 0" },
    { "disable_in_freecam", "0" },
    { "speed_color_jb", "0 255 0" },
    { "indicators_pb_color", "0 255 0" },
    { "distpred_tier_color", "0" },

    { "keys_spacing_mode", "0" },
    { "update_speed", "0" },
    { "indicators_mj_enabled", "0" },
    { "indicators_eb_enabled", "0" },
    { "indicators_px_enabled", "0" },
    { "indicators_tb_enabled", "0" },
    { "indicators_hb_enabled", "0" },
    { "indicators_crouch", "0" },
    { "indicators_abbrs", "1" },
    { "distpred_mode", "0" },
    { "distpred_position", "-1 625" },
    { "distpred_color", "255 80 0" },
    { "distpred_edge", "0" },
    { "distpred_edge_position", "-1 655" },
    { "distpred_edge_color", "255 255 255" },
    { "speed_deadstrafe", "0" },
    { "speed_color_deadstrafe", "255 32 32" },
    { "indicators_ds_enabled", "0" },
    { "indicators_st_enabled", "0" },
    { "indicators_release", "0" },
    { "distpred_energy_color", "255 255 255" },
    { "distpred_energy_loss", "255 0 0" },
    { "indicators_lag", "0" }
};

static const char Base64Url[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

void OnPluginStart_PreferencesCode()
{
    // Codes tell settings apart only by hash, so a new setting's must not match another's.
    for (int i = 0; i < sizeof(CodeSettings); i++)
    {
        if (FindSettingByHash(HashSettingId(CodeSettings[i][0])) != i)
        {
            SetFailState("Preference code hash of %s is already taken", CodeSettings[i][0]);
        }
    }
}

void GeneratePreferencesCode(int client, char[] buffer, int maxlength)
{
    char values[sizeof(CodeSettings)][MHUD_MAX_VALUE];
    for (int i = 0; i < sizeof(CodeSettings); i++)
    {
        Preference preference;
        GetPreferenceById(CodeSettings[i][0], preference);
        GetPreferenceValue(client, preference, values[i]);
    }

    WriteCode(values, buffer, maxlength);
}

bool LoadFromPreferencesCode(int client, const char[] code)
{
    // Old codes don't hold every setting. The ones left empty keep their value.
    char values[sizeof(CodeSettings)][MHUD_MAX_VALUE];
    bool read = code[0] == Base64Url[CODE_VERSION >> 2]
        ? ReadCode(code, values)
        : ReadOldCode(code, values);
    if (!read)
    {
        return false;
    }

    for (int i = 0; i < sizeof(CodeSettings); i++)
    {
        if (values[i][0] != '\0')
        {
            Preference preference;
            GetPreferenceById(CodeSettings[i][0], preference);
            SetPreferenceValue(client, preference, values[i]);
        }
    }

    return true;
}

void WriteCode(const char values[sizeof(CodeSettings)][MHUD_MAX_VALUE], char[] code, int maxlength)
{
    int bytes[1 + sizeof(CodeSettings) * 5];
    int length = 0;
    bytes[length++] = CODE_VERSION;

    for (int i = 0; i < sizeof(CodeSettings); i++)
    {
        if (StrEqual(values[i], CodeSettings[i][1]))
        {
            continue;
        }

        char parts[3][8];
        int partCount = ExplodeString(values[i], " ", parts, sizeof(parts), sizeof(parts[]));
        int number = StringToInt(parts[0]);
        int tag = partCount > 1 ? 3 : number > 1 ? 2 : number;

        int entry = HashSettingId(CodeSettings[i][0]) << 2 | tag;
        bytes[length++] = entry >> 8;
        bytes[length++] = entry & 0xFF;

        if (partCount == 3)
        {
            bytes[length++] = number;
            bytes[length++] = StringToInt(parts[1]);
            bytes[length++] = StringToInt(parts[2]);
        }
        else if (partCount == 2)
        {
            int x = number & 0xFFF;
            int y = StringToInt(parts[1]) & 0xFFF;
            bytes[length++] = x >> 4;
            bytes[length++] = (x & 0xF) << 4 | y >> 8;
            bytes[length++] = y & 0xFF;
        }
        else if (tag == 2)
        {
            bytes[length++] = number;
        }
    }

    EncodeBase64Url(bytes, length, code, maxlength);
}

bool ReadCode(const char[] code, char values[sizeof(CodeSettings)][MHUD_MAX_VALUE])
{
    int[] bytes = new int[strlen(code) + 1];
    int length = DecodeBase64Url(code, bytes);
    if (length == 0 || bytes[0] != CODE_VERSION)
    {
        return false;
    }

    for (int i = 0; i < sizeof(CodeSettings); i++)
    {
        strcopy(values[i], sizeof(values[]), CodeSettings[i][1]);
    }

    int pos = 1;
    while (pos < length)
    {
        int tag = bytes[pos + 1] & 3;
        int size = tag == 3 ? 3 : tag == 2 ? 1 : 0;
        if (pos + 2 + size > length)
        {
            return false;
        }

        int setting = FindSettingByHash(bytes[pos] << 6 | bytes[pos + 1] >> 2);
        pos += 2;

        // A setting this version doesn't have is skipped.
        if (setting != -1)
        {
            int partCount = CountParts(CodeSettings[setting][1]);
            if ((partCount > 1) != (tag == 3))
            {
                return false;
            }

            if (partCount == 3)
            {
                Format(values[setting], sizeof(values[]), "%d %d %d", bytes[pos], bytes[pos + 1], bytes[pos + 2]);
            }
            else if (partCount == 2)
            {
                int x = bytes[pos] << 4 | bytes[pos + 1] >> 4;
                int y = (bytes[pos + 1] & 0xF) << 8 | bytes[pos + 2];
                Format(values[setting], sizeof(values[]), "%d %d", x == 0xFFF ? -1 : x, y == 0xFFF ? -1 : y);
            }
            else
            {
                IntToString(tag == 2 ? bytes[pos] : tag, values[setting], sizeof(values[]));
            }
        }

        pos += size;
    }

    return true;
}

int CountParts(const char[] value)
{
    char parts[4][8];
    return ExplodeString(value, " ", parts, sizeof(parts), sizeof(parts[]));
}

// The low 14 bits of 32-bit FNV-1a.
static int HashSettingId(const char[] id)
{
    int hash = 0x811C9DC5;
    for (int i = 0; id[i] != '\0'; i++)
    {
        hash = (hash ^ id[i]) * 0x01000193;
    }

    return hash & 0x3FFF;
}

static int FindSettingByHash(int hash)
{
    for (int i = 0; i < sizeof(CodeSettings); i++)
    {
        if (HashSettingId(CodeSettings[i][0]) == hash)
        {
            return i;
        }
    }

    return -1;
}

static void EncodeBase64Url(const int[] bytes, int length, char[] code, int maxlength)
{
    int pos = 0;
    for (int bit = 0; bit < length * 8 && pos < maxlength - 1; bit += 6)
    {
        int i = bit / 8;
        int pair = bytes[i] << 8 | (i + 1 < length ? bytes[i + 1] : 0);
        code[pos++] = Base64Url[pair >> (10 - bit % 8) & 0x3F];
    }

    code[pos] = '\0';
}

// Returns the number of bytes, 0 if the code has other characters.
static int DecodeBase64Url(const char[] code, int[] bytes)
{
    int length = 0;
    int buffer = 0;
    int bits = 0;

    for (int i = 0; code[i] != '\0'; i++)
    {
        int value = FindCharInString(Base64Url, code[i]);
        if (value == -1)
        {
            return 0;
        }

        buffer = buffer << 6 | value;
        bits += 6;
        if (bits >= 8)
        {
            bits -= 8;
            bytes[length++] = buffer >> bits & 0xFF;
        }
    }

    return length;
}
