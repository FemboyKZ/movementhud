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

stock char[] GetKeyString(int charID, int keysMode, int spaceMode, bool pressed)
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
