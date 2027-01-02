#include <sourcemod>

#include <cstrike>
#include <sdktools>

#include <gokz/core>
#include <gokz/srs>

#pragma newdecls required
#pragma semicolon 1



public Plugin myinfo =
{
	name = "GOKZ LJ Room",
	author = "catmint",
	description = "Allows players to teleport to the map's LJ room",
	version = GOKZ_SRS_VERSION,
	url = GOKZ_SOURCE_URL
};

bool gB_HasRoom;
float gF_RoomOrigin[3];
float gF_RoomAngles[3];



// =====[ PLUGIN EVENTS ]=====

public void OnPluginStart()
{
	LoadTranslations("gokz-common.phrases");
	LoadTranslations("gokz-ljroom.phrases");

	RegConsoleCmd("sm_lj", CommandLJ, "[KZ] Teleport to the map's LJ room.");
	RegConsoleCmd("sm_ljarea", CommandLJ, "[KZ] Teleport to the map's LJ room.");
	RegConsoleCmd("sm_jsarea", CommandLJ, "[KZ] Teleport to the map's LJ room.");
}

public void OnMapStart()
{
	LoadRoom();
}



// =====[ LJ ROOM ]=====

static void LoadRoom()
{
	gB_HasRoom = false;

	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), "data/gokz-ljroom/ljrooms.txt");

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
		gB_HasRoom = kv.GetDataType("origin") != KvData_None;
		kv.GetVector("origin", gF_RoomOrigin);
		kv.GetVector("angles", gF_RoomAngles);
	}
	delete kv;
}

public Action CommandLJ(int client, int args)
{
	if (!gB_HasRoom)
	{
		GOKZ_PrintToChat(client, true, "%t", "No LJ Room Found");
		return Plugin_Handled;
	}

	if (GOKZ_GetCoreOption(client, Option_Safeguard) > Safeguard_Disabled && GOKZ_GetTimerRunning(client) && GOKZ_GetValidTimer(client))
	{
		GOKZ_PrintToChat(client, true, "%t", "Safeguard - Blocked");
		GOKZ_PlayErrorSound(client);
		return Plugin_Handled;
	}

	if (!IsPlayerAlive(client))
	{
		GOKZ_RespawnPlayer(client);
	}

	TeleportPlayer(client, gF_RoomOrigin, gF_RoomAngles);

	if (GOKZ_StopTimer(client))
	{
		GOKZ_PrintToChat(client, true, "%t", "Timer Stopped (LJ Room)");
	}
	return Plugin_Handled;
}
