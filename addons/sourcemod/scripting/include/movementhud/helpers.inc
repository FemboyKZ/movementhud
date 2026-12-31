stock int MHud_ClampInt(int value, int min, int max, bool wrapToMin = false)
{
	if (value < min)
	{
		return min;
	}

	if (value > max)
	{
		return wrapToMin ? min : max;
	}

	return value;
}

// Numbers it can't read are set to 0.
stock bool MHud_ParseInts(const char[] str, int[] values, int count)
{
	int pos = 0;
	bool valid = true;
	for (int i = 0; i < count; i++)
	{
		int length = StringToIntEx(str[pos], values[i]);
		pos += length;
		valid = valid && length > 0 && (str[pos] == ' ' || str[pos] == '\0');
	}

	while (str[pos] == ' ')
	{
		pos++;
	}

	return valid && str[pos] == '\0';
}

stock bool MHud_CloseEnough(float value1, float value2, float epsilon = 0.000001)
{
	return FloatAbs(value1 - value2) <= epsilon;
}

stock int MHud_GetNextPresetIndex(const char[] currentValue, char[][][] presets, int numPresets)
{
	int currentIndex = MHud_GetCurrentPresetIndex(currentValue, presets, numPresets);
	return MHud_ClampInt(currentIndex + 1, 0, numPresets - 1, true);
}

stock int MHud_GetCurrentPresetIndex(const char[] currentValue, char[][][] presets, int numPresets)
{
	int currentIndex = -1;
	for (int i = 0; i < numPresets; i++)
	{
		if (StrEqual(presets[i][0], currentValue))
		{
			currentIndex = i;
			break;
		}
	}

	return currentIndex;
}
