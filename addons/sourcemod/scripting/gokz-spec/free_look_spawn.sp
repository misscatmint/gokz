/*
	Lets players leave free look by spawning where the camera is.
*/



void SpawnAtCamera(int client)
{
	if (GetObserverMode(client) != ObsMode_Roaming)
	{
		GOKZ_PrintToChat(client, true, "%t", "Freecam Spawn Failure (Not in Freecam)");
		GOKZ_PlayErrorSound(client);
		return;
	}

	bool timerRunning = GOKZ_GetTimerRunning(client);
	if (GOKZ_GetCoreOption(client, Option_Safeguard) > Safeguard_Disabled && timerRunning && GOKZ_GetValidTimer(client))
	{
		GOKZ_PrintToChat(client, true, "%t", "Safeguard - Blocked");
		GOKZ_PlayErrorSound(client);
		return;
	}

	float origin[3], angles[3];
	if (!GetSpawnOriginAtCamera(client, origin))
	{
		GOKZ_PrintToChat(client, true, "%t", "Freecam Spawn Failure (No Room)");
		GOKZ_PlayErrorSound(client);
		return;
	}
	GetClientEyeAngles(client, angles);
	angles[2] = 0.0;

	if (timerRunning)
	{
		GOKZ_StopTimer(client);
		GOKZ_PrintToChat(client, true, "%t", "Timer Stopped (Freecam Spawn)");
	}
	GOKZ_RespawnPlayer(client, .restorePos = false);
	TeleportPlayer(client, origin, angles);
}

// Finds where to put the player's feet so they see from where the camera is, or from higher up if the floor is too close
static bool GetSpawnOriginAtCamera(int client, float origin[3])
{
	float eyePosition[3];
	GetClientEyePosition(client, eyePosition);
	origin = eyePosition;
	origin[2] -= STANDING_EYE_HEIGHT;
	if (HasRoomToSpawn(origin))
	{
		return true;
	}

	TR_TraceHullFilter(eyePosition, origin, PLAYER_MINS, view_as<float>({16.0, 16.0, 1.0}), MASK_PLAYERSOLID, TraceEntityFilterPlayers);
	if (TR_StartSolid())
	{
		return false;
	}
	TR_GetEndPosition(origin);
	return HasRoomToSpawn(origin);
}

// Only checks for crouching room, as TeleportPlayer makes the player crouch when they can't stand
static bool HasRoomToSpawn(const float origin[3])
{
	TR_TraceHullFilter(origin, origin, PLAYER_MINS, PLAYER_MAXS_DUCKED, MASK_PLAYERSOLID, TraceEntityFilterPlayers);
	return !TR_DidHit();
}
