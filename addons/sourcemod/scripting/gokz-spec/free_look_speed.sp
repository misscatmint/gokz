/*
	Lets players choose how fast the camera flies in free look.

	The speed is a server-wide ConVar, so it only has the player's value
	while the server runs their command.
*/

#define FREE_LOOK_SPEED_OPTION_NAME "GOKZ - Freecam Speed"
#define FREE_LOOK_SPEED_OPTION_DESCRIPTION "Freecam Speed - 0 = 0.5x, 1 = 1x, 2 = 2x, 3 = 4x"
#define FREE_LOOK_SPEED_COUNT 4
#define FREE_LOOK_SPEED_DEFAULT 1

static const float speedMultipliers[FREE_LOOK_SPEED_COUNT] = { 0.5, 1.0, 2.0, 4.0 };
static const char speedNames[FREE_LOOK_SPEED_COUNT][] = { "0.5x", "1x", "2x", "4x" };
static ConVar specSpeed;
static bool speedChanged;
static float serverSpeed;



// =====[ EVENTS ]=====

void OnPluginStart_FreeLookSpeed()
{
	// Otherwise every change would be announced in chat and sent to all players.
	specSpeed = FindConVar("sv_specspeed");
	specSpeed.Flags &= ~(FCVAR_NOTIFY | FCVAR_REPLICATED);
}

void OnPlayerRunCmd_FreeLookSpeed(int client)
{
	RestoreServerSpeed();
	if (!IsFakeClient(client) && GetObserverMode(client) == ObsMode_Roaming)
	{
		serverSpeed = specSpeed.FloatValue;
		specSpeed.FloatValue = serverSpeed * GetSpeedMultiplier(client);
		speedChanged = true;
	}
}

void OnPlayerRunCmdPost_FreeLookSpeed()
{
	RestoreServerSpeed();
}



// =====[ PUBLIC ]=====

void RegisterFreeLookSpeedOption()
{
	GOKZ_RegisterOption(FREE_LOOK_SPEED_OPTION_NAME, FREE_LOOK_SPEED_OPTION_DESCRIPTION, OptionType_Int, FREE_LOOK_SPEED_DEFAULT, 0, FREE_LOOK_SPEED_COUNT - 1);
}

// The client predicts its own movement, so it needs the speed too
void ReplicateFreeLookSpeed(int client)
{
	char value[16];
	FloatToString(specSpeed.FloatValue * GetSpeedMultiplier(client), value, sizeof(value));
	specSpeed.ReplicateToClient(client, value);
}

void GetFreeLookSpeedName(int client, char[] buffer, int maxlength)
{
	strcopy(buffer, maxlength, speedNames[GOKZ_GetOption(client, FREE_LOOK_SPEED_OPTION_NAME)]);
}



// =====[ PRIVATE ]=====

static float GetSpeedMultiplier(int client)
{
	return speedMultipliers[GOKZ_GetOption(client, FREE_LOOK_SPEED_OPTION_NAME)];
}

static void RestoreServerSpeed()
{
	if (speedChanged)
	{
		specSpeed.FloatValue = serverSpeed;
		speedChanged = false;
	}
}
