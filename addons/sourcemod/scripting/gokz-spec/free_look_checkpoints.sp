/*
	Checkpoints for the camera in free look.

	These are separate from the player's own checkpoints, so that using them
	never affects a run.
*/

enum struct FreeLookCheckpoint
{
	float origin[3];
	float angles[3];
}

static ArrayList checkpoints[MAXPLAYERS + 1];
static int checkpointIndex[MAXPLAYERS + 1];
static int checkpointCount[MAXPLAYERS + 1];
static int teleportCount[MAXPLAYERS + 1];
static bool canUndo[MAXPLAYERS + 1];
static float undoOrigin[MAXPLAYERS + 1][3];
static float undoAngles[MAXPLAYERS + 1][3];



// =====[ EVENTS ]=====

void OnClientPutInServer_FreeLookCheckpoints(int client)
{
	delete checkpoints[client];
	checkpoints[client] = new ArrayList(sizeof(FreeLookCheckpoint));
	checkpointIndex[client] = -1;
	checkpointCount[client] = 0;
	teleportCount[client] = 0;
	canUndo[client] = false;
}

// Takes over the player's checkpoint commands while they're in free look
public Action CommandFreeLookCheckpoint(int client, const char[] command, int argc)
{
	if (!IsValidClient(client) || GetObserverMode(client) != ObsMode_Roaming)
	{
		return Plugin_Continue;
	}
	RunFreeLookCheckpointCommand(client, command);
	return Plugin_Handled;
}



// =====[ PUBLIC ]=====

void RunFreeLookCheckpointCommand(int client, const char[] command)
{
	if (StrEqual(command, "sm_checkpoint"))
	{
		MakeCheckpoint(client);
	}
	else if (StrEqual(command, "sm_gocheck"))
	{
		TeleportToCheckpoint(client, 0, "Can't Teleport (No Checkpoints)");
	}
	else if (StrEqual(command, "sm_prev"))
	{
		TeleportToCheckpoint(client, -1, "Can't Prev CP (No Checkpoints)");
	}
	else if (StrEqual(command, "sm_next"))
	{
		TeleportToCheckpoint(client, 1, "Can't Next CP (No Checkpoints)");
	}
	else if (StrEqual(command, "sm_undo"))
	{
		UndoTeleport(client);
	}
}

// Offset is 0 for the current checkpoint, -1 for the previous one and 1 for the next one
bool HasFreeLookCheckpoint(int client, int offset)
{
	int index = checkpointIndex[client] + offset;
	return index >= 0 && index < checkpoints[client].Length;
}

int GetFreeLookCheckpointCount(int client)
{
	return checkpointCount[client];
}

int GetFreeLookTeleportCount(int client)
{
	return teleportCount[client];
}

bool CanUndoFreeLookTeleport(int client)
{
	return canUndo[client];
}

void SaveFreeLookUndo(int client)
{
	GetClientAbsOrigin(client, undoOrigin[client]);
	GetClientEyeAngles(client, undoAngles[client]);
	canUndo[client] = true;
}

void TeleportCamera(int client, const float origin[3], const float angles[3])
{
	SaveFreeLookUndo(client);
	teleportCount[client]++;
	TeleportEntity(client, origin, angles, view_as<float>({0.0, 0.0, 0.0}));
	// Otherwise this would count as flying through any teleports in between.
	GetClientEyePosition(client, gF_OldEyePosition[client]);
	if (GOKZ_GetCoreOption(client, Option_TeleportSounds) == TeleportSounds_Enabled)
	{
		GOKZ_EmitSoundToClient(client, GOKZ_SOUND_TELEPORT, _, "Teleport");
	}
	RefreshFreeLookMenu(client);
}



// =====[ PRIVATE ]=====

static void MakeCheckpoint(int client)
{
	FreeLookCheckpoint checkpoint;
	GetClientAbsOrigin(client, checkpoint.origin);
	GetClientEyeAngles(client, checkpoint.angles);

	// Like the player's own checkpoints, a new one replaces those after the current one.
	checkpoints[client].Resize(checkpointIndex[client] + 1);
	checkpoints[client].PushArray(checkpoint);
	if (checkpoints[client].Length > GOKZ_MAX_CHECKPOINTS)
	{
		checkpoints[client].Erase(0);
	}
	checkpointIndex[client] = checkpoints[client].Length - 1;
	checkpointCount[client]++;

	if (GOKZ_GetCoreOption(client, Option_CheckpointSounds) == CheckpointSounds_Enabled)
	{
		GOKZ_EmitSoundToClient(client, GOKZ_SOUND_CHECKPOINT, _, "Checkpoint");
	}
	if (GOKZ_GetCoreOption(client, Option_CheckpointMessages) == CheckpointMessages_Enabled)
	{
		GOKZ_PrintToChat(client, true, "%t", "Make Checkpoint", checkpointCount[client]);
	}
	RefreshFreeLookMenu(client);
}

static void TeleportToCheckpoint(int client, int offset, const char[] errorPhrase)
{
	if (!HasFreeLookCheckpoint(client, offset))
	{
		GOKZ_PrintToChat(client, true, "%t", errorPhrase);
		GOKZ_PlayErrorSound(client);
		return;
	}
	checkpointIndex[client] += offset;
	FreeLookCheckpoint checkpoint;
	checkpoints[client].GetArray(checkpointIndex[client], checkpoint);
	TeleportCamera(client, checkpoint.origin, checkpoint.angles);
}

static void UndoTeleport(int client)
{
	if (!canUndo[client])
	{
		GOKZ_PrintToChat(client, true, "%t", "Can't Undo (No Teleports)");
		GOKZ_PlayErrorSound(client);
		return;
	}
	// Copied because teleporting saves a new undo position over this one.
	float origin[3], angles[3];
	origin = undoOrigin[client];
	angles = undoAngles[client];
	TeleportCamera(client, origin, angles);
}
