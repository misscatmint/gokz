/*
	Finds where the mapping API's teleport triggers lead, so free look can follow them.

	The game doesn't keep their keyvalues, so these come from the map's entity lump.
*/

static StringMap destinations; // Keyed by the Hammer ID of the trigger



// =====[ EVENTS ]=====

void AskPluginLoad2_ClimbTeleports()
{
	// SourceMod 1.11 doesn't have these.
	MarkNativeAsOptional("EntityLump.Get");
	MarkNativeAsOptional("EntityLump.Length");
	MarkNativeAsOptional("EntityLumpEntry.Get");
	MarkNativeAsOptional("EntityLumpEntry.FindKey");
}

void OnPluginStart_ClimbTeleports()
{
	destinations = new StringMap();
}

void OnMapStart_ClimbTeleports()
{
	destinations.Clear();
	if (GetFeatureStatus(FeatureType_Native, "EntityLump.Get") != FeatureStatus_Available)
	{
		return;
	}
	for (int i = 0; i < EntityLump.Length(); i++)
	{
		EntityLumpEntry entry = EntityLump.Get(i);
		StoreDestination(entry);
		delete entry;
	}
}



// =====[ PUBLIC ]=====

bool GetClimbTeleportDestination(int entity, char[] buffer, int maxlength)
{
	char hammerID[16];
	IntToString(GetEntProp(entity, Prop_Data, "m_iHammerID"), hammerID, sizeof(hammerID));
	return destinations.GetString(hammerID, buffer, maxlength);
}



// =====[ PRIVATE ]=====

static void StoreDestination(EntityLumpEntry entry)
{
	char value[64];
	entry.GetNextKey("targetname", value, sizeof(value));
	if (!StrEqual(value, GOKZ_TELEPORT_TRIGGER_NAME, false))
	{
		return;
	}
	entry.GetNextKey("classname", value, sizeof(value));
	if (!StrEqual(value, "trigger_multiple", false))
	{
		return;
	}
	// The other types are bhop blocks, and a delay is for players who take too long.
	entry.GetNextKey("climb_teleport_type", value, sizeof(value));
	if (StringToInt(value) != view_as<int>(TeleportType_Normal))
	{
		return;
	}
	entry.GetNextKey("climb_teleport_delay", value, sizeof(value));
	if (StringToFloat(value) > 0.0)
	{
		return;
	}

	char hammerID[16];
	entry.GetNextKey("hammerid", hammerID, sizeof(hammerID));
	entry.GetNextKey("climb_teleport_destination", value, sizeof(value));
	destinations.SetString(hammerID, value);
}
