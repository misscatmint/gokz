#include <sourcemod>

#include <gokz/core>
#include <gokz/srs>
#include <gokz/global>
#include <gokz/globalbroadcast>

#pragma newdecls required
#pragma semicolon 1



public Plugin myinfo =
{
	name = "GOKZ Global Broadcast",
	author = "catmint",
	description = "Lets other plugins broadcast global records and top times",
	version = GOKZ_SRS_VERSION,
	url = GOKZ_SOURCE_URL
};



// =====[ PLUGIN EVENTS ]=====

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	CreateNative("GOKZ_GB_BroadcastTopTime", Native_BroadcastTopTime);
	CreateNative("GOKZ_GB_BroadcastTopTimeByName", Native_BroadcastTopTimeByName);
	RegPluginLibrary("gokz-globalbroadcast");
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("gokz-global.phrases");
}



// =====[ NATIVES ]=====

public int Native_BroadcastTopTime(Handle plugin, int numParams)
{
	char prefix[128], name[MAX_NAME_LENGTH];
	GetNativeString(1, prefix, sizeof(prefix));
	GetClientName(GetNativeCell(2), name, sizeof(name));
	BroadcastTopTime(prefix, name, GetNativeCell(3), GetNativeCell(4), GetNativeCell(5), GetNativeCell(6), GetNativeCell(7));
	return 0;
}

public int Native_BroadcastTopTimeByName(Handle plugin, int numParams)
{
	char prefix[128], name[MAX_NAME_LENGTH];
	GetNativeString(1, prefix, sizeof(prefix));
	GetNativeString(2, name, sizeof(name));
	BroadcastTopTime(prefix, name, GetNativeCell(3), GetNativeCell(4), GetNativeCell(5), GetNativeCell(6), GetNativeCell(7));
	return 0;
}



// =====[ PRIVATE ]=====

// Same rules as AnnounceNewTopTime in gokz-global
static void BroadcastTopTime(const char[] prefix, const char[] name, int course, int mode, int timeType, int rank, int rankOverall)
{
	if (rankOverall != 0)
	{
		PrintRank(prefix, name, course, mode, TimeType_Nub, rankOverall);
	}
	if (timeType == TimeType_Pro)
	{
		PrintRank(prefix, name, course, mode, TimeType_Pro, rank);
	}

	if (rankOverall == 1 || timeType == TimeType_Pro && rank == 1)
	{
		GOKZ_EmitSoundToAll(GL_SOUND_NEW_RECORD, _, "World Record");
	}
}

static void PrintRank(const char[] prefix, const char[] name, int course, int mode, int timeType, int rank)
{
	char phrase[64], line[1024];
	FormatEx(phrase, sizeof(phrase), "New Global %s (%s)",
		rank == 1 ? (course == 0 ? "Record" : "Bonus Record") : (course == 0 ? "Top Time" : "Top Bonus Time"),
		gC_TimeTypeNames[timeType]);

	for (int client = 1; client <= MaxClients; client++)
	{
		if (!IsClientInGame(client))
		{
			continue;
		}

		// The phrases take a client index. 0 gives "Console", which is then replaced.
		if (rank == 1 && course == 0)
		{
			FormatEx(line, sizeof(line), "%T", phrase, client, 0, gC_ModeNamesShort[mode]);
		}
		else if (rank == 1)
		{
			FormatEx(line, sizeof(line), "%T", phrase, client, 0, course, gC_ModeNamesShort[mode]);
		}
		else if (course == 0)
		{
			FormatEx(line, sizeof(line), "%T", phrase, client, 0, rank, gC_ModeNamesShort[mode]);
		}
		else
		{
			FormatEx(line, sizeof(line), "%T", phrase, client, 0, rank, course, gC_ModeNamesShort[mode]);
		}
		ReplaceStringEx(line, sizeof(line), "Console", name);
		GOKZ_PrintToChat(client, prefix[0] == '\0', "%s%s", prefix, line);
	}
}
