/*
	Lets players choose how fast they noclip, and whether triggers affect them.

	The speed is a server-wide ConVar, so it only has the player's value
	while the server runs their command.
*/

#define NOCLIP_SPEED_OPTION_NAME "GOKZ HUD - Noclip Speed"
#define NOCLIP_SPEED_OPTION_DESCRIPTION "Noclip Speed - 0 = 0.5x, 1 = 1x, 2 = 2x, 3 = 4x"
#define NOCLIP_SPEED_COUNT 4
#define NOCLIP_SPEED_DEFAULT 1

static const float speedMultipliers[NOCLIP_SPEED_COUNT] = { 0.5, 1.0, 2.0, 4.0 };
static const char speedNames[NOCLIP_SPEED_COUNT][] = { "0.5x", "1x", "2x", "4x" };
static ConVar noclipSpeed;
static bool speedChanged;
static float serverSpeed;
static bool oldNoclipping[MAXPLAYERS + 1];



// =====[ EVENTS ]=====

void OnPluginStart_Noclip()
{
	// Otherwise every change would be announced in chat and sent to all players.
	noclipSpeed = FindConVar("sv_noclipspeed");
	noclipSpeed.Flags &= ~(FCVAR_NOTIFY | FCVAR_REPLICATED);
}

void OnOptionsMenuReady_Noclip()
{
	GOKZ_RegisterOption(NOCLIP_SPEED_OPTION_NAME, NOCLIP_SPEED_OPTION_DESCRIPTION, OptionType_Int, NOCLIP_SPEED_DEFAULT, 0, NOCLIP_SPEED_COUNT - 1);
}

void OnClientPutInServer_Noclip(int client)
{
	oldNoclipping[client] = false;
}

void OnPlayerRunCmd_Noclip(int client)
{
	RestoreServerSpeed();
	if (!IsFakeClient(client) && Movement_GetNoclipping(client))
	{
		serverSpeed = noclipSpeed.FloatValue;
		noclipSpeed.FloatValue = serverSpeed * GetSpeedMultiplier(client);
		speedChanged = true;
	}
}

void OnPlayerRunCmdPost_Noclip(int client)
{
	RestoreServerSpeed();
	if (IsFakeClient(client))
	{
		return;
	}

	bool noclipping = Movement_GetNoclipping(client);
	if (noclipping && !oldNoclipping[client])
	{
		ReplicateSpeed(client);
	}
	oldNoclipping[client] = noclipping;
}

void OnOptionChanged_Noclip(int client, const char[] option)
{
	if (!StrEqual(option, NOCLIP_SPEED_OPTION_NAME))
	{
		return;
	}

	char speed[8];
	GetNoclipSpeedName(client, speed, sizeof(speed));
	GOKZ_PrintToChat(client, true, "%t", "Option - Noclip Speed", speed);
	// Everyone else gets it when they start noclipping.
	if (oldNoclipping[client])
	{
		ReplicateSpeed(client);
	}
	SetForceUpdateTPMenu(client);
}



// =====[ PUBLIC ]=====

void CycleNoclipSpeed(int client)
{
	GOKZ_CycleOption(client, NOCLIP_SPEED_OPTION_NAME);
}

void GetNoclipSpeedName(int client, char[] buffer, int maxlength)
{
	strcopy(buffer, maxlength, speedNames[GOKZ_GetOption(client, NOCLIP_SPEED_OPTION_NAME)]);
}

bool GetNoclipTriggersEnabled(int client)
{
	return GetEntProp(client, Prop_Send, "m_CollisionGroup") != GOKZ_COLLISION_GROUP_NOTRIGGER;
}

void ToggleNoclipTriggers(int client)
{
	// The menu can still be open just after noclip ends, when triggers have to stay on.
	if (!IsPlayerAlive(client) || !Movement_GetNoclipping(client))
	{
		return;
	}
	SetEntProp(client, Prop_Send, "m_CollisionGroup",
		GetNoclipTriggersEnabled(client) ? GOKZ_COLLISION_GROUP_NOTRIGGER : GOKZ_COLLISION_GROUP_STANDARD);
}



// =====[ PRIVATE ]=====

static float GetSpeedMultiplier(int client)
{
	return speedMultipliers[GOKZ_GetOption(client, NOCLIP_SPEED_OPTION_NAME)];
}

// The client predicts its own movement, so it needs the speed too
static void ReplicateSpeed(int client)
{
	char value[16];
	FloatToString(noclipSpeed.FloatValue * GetSpeedMultiplier(client), value, sizeof(value));
	noclipSpeed.ReplicateToClient(client, value);
}

static void RestoreServerSpeed()
{
	if (speedChanged)
	{
		noclipSpeed.FloatValue = serverSpeed;
		speedChanged = false;
	}
}
