/*
	Miscellaneous functions.
*/



// =====[ COMPLETION MVP STARS ]=====

void CompletionMVPStarsUpdate(int client)
{
	DB_GetCompletion(client, GetSteamAccountID(client), GOKZ_GetDefaultMode(), false);
}

void CompletionMVPStarsUpdateAll()
{
	for (int client = 1; client <= MaxClients; client++)
	{
		if (IsClientInGame(client) && !IsFakeClient(client))
		{
			CompletionMVPStarsUpdate(client);
		}
	}
}



// =====[ ANNOUNCEMENTS ]=====

void PrecacheAnnouncementSounds()
{
	if (!LoadSounds())
	{
		SetFailState("Failed to load file: \"%s\".", LR_CFG_SOUNDS);
	}
}

static bool LoadSounds()
{
	KeyValues kv = new KeyValues("sounds");
	if (!kv.ImportFromFile(LR_CFG_SOUNDS))
	{
		return false;
	}

	char downloadPath[256];

	kv.GetString("beatrecord", gC_BeatRecordSound, sizeof(gC_BeatRecordSound));
	FormatEx(downloadPath, sizeof(downloadPath), "sound/%s", gC_BeatRecordSound);
	AddFileToDownloadsTable(downloadPath);
	PrecacheSound(gC_BeatRecordSound, true);

	delete kv;
	return true;
}

static void PlayBeatRecordSound()
{
	GOKZ_EmitSoundToAll(gC_BeatRecordSound, _, "Server Record");
}

void AnnounceNewTime(
	int client, 
	int course, 
	int mode, 
	float runTime, 
	int teleportsUsed, 
	bool firstTime, 
	float pbDiff, 
	int rank, 
	int maxRank, 
	bool firstTimePro, 
	float pbDiffPro, 
	int rankPro, 
	int maxRankPro)
{
	char name[MAX_NAME_LENGTH], map[64];
	GetClientName(client, name, sizeof(name));
	GetCurrentMapDisplayName(map, sizeof(map));

	if (teleportsUsed == 0)
	{
		BroadcastTime("", name, map, course, mode, runTime, TimeType_Pro, firstTimePro, pbDiffPro, rankPro, maxRankPro);
	}
	else
	{
		BroadcastTime("", name, map, course, mode, runTime, TimeType_Nub, firstTime, pbDiff, rank, maxRank);
	}
}

void BroadcastTime(
	const char[] prefix,
	const char[] name,
	const char[] map,
	int course,
	int mode,
	float runTime,
	int timeType,
	bool firstTime,
	float pbDiff,
	int rank,
	int maxRank)
{
	// Main Course
	if (course == 0)
	{
		// Main Course PRO Times
		if (timeType == TimeType_Pro)
		{
			if (firstTime)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Time - First Time (PRO)",
					name, GOKZ_FormatTime(runTime), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else if (pbDiff < 0)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Time - Beat PB (PRO)",
					name, GOKZ_FormatTime(runTime), GOKZ_FormatTime(FloatAbs(pbDiff)), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Time - Miss PB (PRO)",
					name, GOKZ_FormatTime(runTime), GOKZ_FormatTime(pbDiff), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
		}
		// Main Course NUB Times
		else
		{
			if (firstTime)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Time - First Time",
					name, GOKZ_FormatTime(runTime), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else if (pbDiff < 0)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Time - Beat PB",
					name, GOKZ_FormatTime(runTime), GOKZ_FormatTime(FloatAbs(pbDiff)), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Time - Miss PB",
					name, GOKZ_FormatTime(runTime), GOKZ_FormatTime(pbDiff), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
		}
	}
	// Bonus Course
	else
	{
		// Bonus Course PRO Times
		if (timeType == TimeType_Pro)
		{
			if (firstTime)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Time - First Time (PRO)",
					name, course, GOKZ_FormatTime(runTime), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else if (pbDiff < 0)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Time - Beat PB (PRO)",
					name, course, GOKZ_FormatTime(runTime), GOKZ_FormatTime(FloatAbs(pbDiff)), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Time - Miss PB (PRO)",
					name, course, GOKZ_FormatTime(runTime), GOKZ_FormatTime(pbDiff), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
		}
		// Bonus Course NUB Times
		else
		{
			if (firstTime)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Time - First Time",
					name, course, GOKZ_FormatTime(runTime), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else if (pbDiff < 0)
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Time - Beat PB",
					name, course, GOKZ_FormatTime(runTime), GOKZ_FormatTime(FloatAbs(pbDiff)), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
			else
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Time - Miss PB",
					name, course, GOKZ_FormatTime(runTime), GOKZ_FormatTime(pbDiff), rank, maxRank, gC_ModeNamesShort[mode], map);
			}
		}
	}
}

void AnnounceNewRecord(int client, int course, int mode, int recordType)
{
	char name[MAX_NAME_LENGTH], map[64];
	GetClientName(client, name, sizeof(name));
	GetCurrentMapDisplayName(map, sizeof(map));
	BroadcastRecord("", name, map, course, mode, recordType);
}

void BroadcastRecord(const char[] prefix, const char[] name, const char[] map, int course, int mode, int recordType)
{
	if (course == 0)
	{
		switch (recordType)
		{
			case RecordType_Nub:
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Record (NUB)", name, gC_ModeNamesShort[mode], map);
			}
			case RecordType_Pro:
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Record (PRO)", name, gC_ModeNamesShort[mode], map);
			}
			case RecordType_NubAndPro:
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Record (NUB and PRO)", name, gC_ModeNamesShort[mode], map);
			}
		}
	}
	else
	{
		switch (recordType)
		{
			case RecordType_Nub:
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Record (NUB)", name, course, gC_ModeNamesShort[mode], map);
			}
			case RecordType_Pro:
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Record (PRO)", name, course, gC_ModeNamesShort[mode], map);
			}
			case RecordType_NubAndPro:
			{
				GOKZ_PrintToChatAll(prefix[0] == '\0', "%s%t", prefix, "New Bonus Record (NUB and PRO)", name, course, course, gC_ModeNamesShort[mode], map);
			}
		}
	}

	PlayBeatRecordSound(); // Play sound!
}



// =====[ MISSED RECORD TRACKING ]=====

void ResetRecordMissed(int client)
{
	for (int timeType = 0; timeType < TIMETYPE_COUNT; timeType++)
	{
		gB_RecordMissed[client][timeType] = false;
	}
}

void UpdateRecordMissed(int client)
{
	if (!GOKZ_GetTimerRunning(client) || gB_RecordMissed[client][TimeType_Nub] && gB_RecordMissed[client][TimeType_Pro])
	{
		return;
	}

	int course = GOKZ_GetCourse(client);
	int mode = GOKZ_GetCoreOption(client, Option_Mode);
	float currentTime = GOKZ_GetTime(client);

	bool nubRecordExists = gB_RecordExistsCache[course][mode][TimeType_Nub];
	float nubRecordTime = gF_RecordTimesCache[course][mode][TimeType_Nub];
	bool nubRecordMissed = gB_RecordMissed[client][TimeType_Nub];
	bool proRecordExists = gB_RecordExistsCache[course][mode][TimeType_Pro];
	float proRecordTime = gF_RecordTimesCache[course][mode][TimeType_Pro];
	bool proRecordMissed = gB_RecordMissed[client][TimeType_Pro];

	if (nubRecordExists && !nubRecordMissed && currentTime >= nubRecordTime)
	{
		gB_RecordMissed[client][TimeType_Nub] = true;

		// Check if nub record is also the pro record, and call the forward appropriately
		if (proRecordExists && FloatAbs(nubRecordTime - proRecordTime) < EPSILON)
		{
			gB_RecordMissed[client][TimeType_Pro] = true;
			Call_OnRecordMissed(client, nubRecordTime, course, mode, Style_Normal, RecordType_NubAndPro);
		}
		else
		{
			Call_OnRecordMissed(client, nubRecordTime, course, mode, Style_Normal, RecordType_Nub);
		}
	}
	else if (proRecordExists && !proRecordMissed && currentTime >= proRecordTime)
	{
		gB_RecordMissed[client][TimeType_Pro] = true;
		Call_OnRecordMissed(client, proRecordTime, course, mode, Style_Normal, RecordType_Pro);
	}
}



// =====[ MISSED PB TRACKING ]=====

#define MISSED_PB_SOUND "buttons/button18.wav"

void ResetPBMissed(int client)
{
	for (int timeType = 0; timeType < TIMETYPE_COUNT; timeType++)
	{
		gB_PBMissed[client][timeType] = false;
	}
}

void UpdatePBMissed(int client)
{
	if (!GOKZ_GetTimerRunning(client) || gB_PBMissed[client][TimeType_Nub] && gB_PBMissed[client][TimeType_Pro])
	{
		return;
	}

	int course = GOKZ_GetCourse(client);
	int mode = GOKZ_GetCoreOption(client, Option_Mode);
	float currentTime = GOKZ_GetTime(client);

	bool nubPBExists = gB_PBExistsCache[client][course][mode][TimeType_Nub];
	float nubPBTime = gF_PBTimesCache[client][course][mode][TimeType_Nub];
	bool nubPBMissed = gB_PBMissed[client][TimeType_Nub];
	bool proPBExists = gB_PBExistsCache[client][course][mode][TimeType_Pro];
	float proPBTime = gF_PBTimesCache[client][course][mode][TimeType_Pro];
	bool proPBMissed = gB_PBMissed[client][TimeType_Pro];

	if (nubPBExists && !nubPBMissed && currentTime >= nubPBTime)
	{
		gB_PBMissed[client][TimeType_Nub] = true;

		// Check if nub PB is also the pro PB, and call the forward appropriately
		if (proPBExists && FloatAbs(nubPBTime - proPBTime) < EPSILON)
		{
			gB_PBMissed[client][TimeType_Pro] = true;
			Call_OnPBMissed(client, nubPBTime, course, mode, Style_Normal, RecordType_NubAndPro);
		}
		else
		{
			Call_OnPBMissed(client, nubPBTime, course, mode, Style_Normal, RecordType_Nub);
		}
	}
	else if (proPBExists && !proPBMissed && currentTime >= proPBTime)
	{
		gB_PBMissed[client][TimeType_Pro] = true;
		Call_OnPBMissed(client, proPBTime, course, mode, Style_Normal, RecordType_Pro);
	}
}

void DoPBMissedReport(int client, float pbTime, int recordType)
{
	switch (recordType)
	{
		case RecordType_Nub:GOKZ_PrintToChat(client, true, "%t", "Missed PB (NUB)", GOKZ_FormatTime(pbTime));
		case RecordType_Pro:GOKZ_PrintToChat(client, true, "%t", "Missed PB (PRO)", GOKZ_FormatTime(pbTime));
		case RecordType_NubAndPro:GOKZ_PrintToChat(client, true, "%t", "Missed PB (NUB and PRO)", GOKZ_FormatTime(pbTime));
	}
	GOKZ_EmitSoundToClient(client, MISSED_PB_SOUND, _, "Missed PB");
} 