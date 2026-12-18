/*
	Hooks between the LJ room destination and GOKZ.
*/



static bool ljRoomExists;
static float ljRoomOrigin[3];
static float ljRoomAngles[3];

// =====[ EVENTS ]=====

void OnMapStart_MapLJRoom()
{
	ljRoomExists = false;
	ljRoomOrigin = {0.0, 0.0, 0.0};
	ljRoomAngles = {0.0, 0.0, 0.0};
}

void OnEntitySpawned_MapLJRoom(int entity)
{
	char buffer[32];

	GetEntityClassname(entity, buffer, sizeof(buffer));
	if (!StrEqual("info_teleport_destination", buffer, false))
	{
		return;
	}

	GetEntityName(entity, buffer, sizeof(buffer));
	if (StrEqual(GOKZ_JUMPSTAT_AREA_NAME, buffer, false))
	{
		StoreLJRoom(entity);
	}
}

void OnConfigsExecuted_MapLJRoom()
{
	if (ljRoomExists)
	{
		return;
	}

	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), GOKZ_LJ_ROOMS_FILE);

	KeyValues kv = new KeyValues("ljrooms");
	if (!kv.ImportFromFile(path))
	{
		LogError("Failed to load file: \"%s\".", path);
		delete kv;
		return;
	}

	char map[PLATFORM_MAX_PATH];
	GetCurrentMapDisplayName(map, sizeof(map));

	if (kv.JumpToKey(map))
	{
		ljRoomExists = kv.GetDataType("origin") != KvData_None;
		kv.GetVector("origin", ljRoomOrigin);
		kv.GetVector("angles", ljRoomAngles);
	}
	delete kv;
}

bool GetLJRoomPosition(float origin[3], float angles[3])
{
	if (!ljRoomExists)
	{
		return false;
	}

	origin = ljRoomOrigin;
	angles = ljRoomAngles;

	return true;
}

// =====[ PRIVATE ]=====

static void StoreLJRoom(int entity)
{
	float origin[3], angles[3];
	GetEntPropVector(entity, Prop_Send, "m_vecOrigin", origin);
	GetEntPropVector(entity, Prop_Data, "m_angRotation", angles);
	angles[2] = 0.0; // Roll should always be 0.0

	ljRoomExists = true;
	ljRoomOrigin = origin;
	ljRoomAngles = angles;
}
