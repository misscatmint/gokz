/*
	Moves the camera to the start or end of a course in free look.

	GOKZ's own commands would take the player out of free look, and could end
	their run.
*/



// =====[ EVENTS ]=====

public Action CommandFreeLookStart(int client, const char[] command, int argc)
{
	if (!IsValidClient(client) || GetObserverMode(client) != ObsMode_Roaming)
	{
		return Plugin_Continue;
	}
	float origin[3], angles[3];
	if (GOKZ_GetStartPosition(client, origin, angles) == StartPositionType_Spawn)
	{
		GetValidSpawn(origin, angles);
	}
	RaiseToEyeHeight(client, origin);
	TeleportCamera(client, origin, angles);
	return Plugin_Handled;
}

public Action CommandFreeLookMain(int client, const char[] command, int argc)
{
	if (!IsValidClient(client) || GetObserverMode(client) != ObsMode_Roaming)
	{
		return Plugin_Continue;
	}
	TeleportCameraToCourse(client, 0, true);
	return Plugin_Handled;
}

public Action CommandFreeLookBonus(int client, const char[] command, int argc)
{
	if (!IsValidClient(client) || GetObserverMode(client) != ObsMode_Roaming)
	{
		return Plugin_Continue;
	}
	int bonus = 1;
	if (argc > 0)
	{
		char argBonus[4];
		GetCmdArg(1, argBonus, sizeof(argBonus));
		bonus = StringToInt(argBonus);
		if (!GOKZ_IsValidCourse(bonus, true))
		{
			GOKZ_PrintToChat(client, true, "%t", "Invalid Bonus Number", argBonus);
			return Plugin_Handled;
		}
	}
	TeleportCameraToCourse(client, bonus, true);
	return Plugin_Handled;
}

public Action CommandFreeLookEnd(int client, const char[] command, int argc)
{
	if (!IsValidClient(client) || GetObserverMode(client) != ObsMode_Roaming)
	{
		return Plugin_Continue;
	}
	int course = GOKZ_GetCourse(client);
	if (argc > 0)
	{
		char argCourse[4];
		GetCmdArg(1, argCourse, sizeof(argCourse));
		course = StringToInt(argCourse); // This is 0, the main course, for "main"
		if (!GOKZ_IsValidCourse(course))
		{
			GOKZ_PrintToChat(client, true, "%t", "Invalid Course Number", argCourse);
			return Plugin_Handled;
		}
	}
	TeleportCameraToCourse(client, course, false);
	return Plugin_Handled;
}



// =====[ PRIVATE ]=====

static void TeleportCameraToCourse(int client, int course, bool isStart)
{
	float origin[3], angles[3];
	if (!GetCoursePosition(course, isStart, origin, angles))
	{
		if (course == 0)
		{
			GOKZ_PrintToChat(client, true, "%t", isStart ? "No Start Found" : "No End Found");
		}
		else
		{
			GOKZ_PrintToChat(client, true, "%t", isStart ? "No Start Found (Bonus)" : "No End Found (Bonus)", course);
		}
		return;
	}
	RaiseToEyeHeight(client, origin);
	TeleportCamera(client, origin, angles);
}

// Prefers the same entities as GOKZ: start positions, then zones, then buttons
static bool GetCoursePosition(int course, bool isStart, float origin[3], float angles[3])
{
	char prefix[32], name[64];
	prefix = "climb_";
	if (course > 0)
	{
		FormatEx(prefix, sizeof(prefix), "climb_bonus%d_", course);
	}

	int entity;
	if (isStart)
	{
		FormatEx(name, sizeof(name), "%sstart", prefix);
		entity = GOKZFindEntityByName(name, "info_teleport_destination");
		if (entity != INVALID_ENT_REFERENCE)
		{
			GetEntityAbsOrigin(entity, origin);
			GetEntPropVector(entity, Prop_Data, "m_angAbsRotation", angles);
			return true;
		}
	}

	FormatEx(name, sizeof(name), "%s%szone", prefix, isStart ? "start" : "end");
	entity = GOKZFindEntityByName(name, "trigger_multiple");
	bool isButton = entity == INVALID_ENT_REFERENCE;
	if (isButton)
	{
		FormatEx(name, sizeof(name), "%s%sbutton", prefix, isStart ? "start" : "end");
		entity = GOKZFindEntityByName(name, "func_button");
		if (entity == INVALID_ENT_REFERENCE)
		{
			return false;
		}
	}

	float entityOrigin[3], distFromCenter[3];
	GetEntityPositions(entity, entityOrigin, origin, angles, distFromCenter);
	if ((isButton || !IsSpawnValid(origin))
		&& !FindValidPositionAroundTimerEntity(entity, origin, angles, isButton))
	{
		origin[2] -= STANDING_EYE_HEIGHT; // Puts the camera right at the button or zone
	}
	return true;
}
