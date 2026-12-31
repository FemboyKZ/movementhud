void GetColorBySpeed(float speed, int rgb[3])
{
    int x = RoundFloat(speed / 50.0) * 32;
    if (x >= 256)
    {
        rgb = { 0, 255, 0 };
        return;
    }

    rgb[0] = (255 - x);
    rgb[1] = x;
    rgb[2] = 0;
}

bool IsClientInFreeCamera(int client)
{
    return GetClientTeam(client) == CS_TEAM_SPECTATOR && GetObserverMode(client) == ObsMode_Roaming;
}

int GetSpectedOrSelf(int client)
{
    if (GetClientTeam(client) != CS_TEAM_SPECTATOR)
    {
        return client;
    }

    int target = GetObserverTarget(client);
    return target == -1 ? client : target;
}

void StripColorBytes(char[] buffer, int maxlength)
{
    int pos = 0;
    char[] output = new char[maxlength];

    int len = strlen(buffer);

    for (int i = 0; i < len; i++)
    {
        bool isColor = buffer[i] >= '\x01' && buffer[i] <= '\x10';
        if (!isColor)
        {
            output[pos++] = buffer[i];
        }
    }

    strcopy(buffer, maxlength, output);
}

void ColorLerp(int rgbFrom[3], int rgbTo[3], float t, int rgbOut[3])
{
    for (int i = 0; i < 3; i++)
    {
        rgbOut[i] = RoundToNearest(rgbFrom[i] * (1 - t) + rgbTo[i] * t);
    }
}