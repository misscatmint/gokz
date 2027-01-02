#include <sourcemod>

#include <cstrike>

#include <gokz/core>
#include <gokz/srs>

#pragma newdecls required
#pragma semicolon 1



public Plugin myinfo = 
{
	name = "GOKZ Spectate Menu", 
	author = "DanZay", 
	description = "Provides easy ways to spectate players", 
	version = GOKZ_SRS_VERSION, 
	url = GOKZ_SOURCE_URL
};


// Whether !spec @me put the client in free look, which the spectate keys then don't end
bool gB_FreeLookLocked[MAXPLAYERS + 1];



// =====[ PLUGIN EVENTS ]=====

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	RegPluginLibrary("gokz-spec");
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("common.phrases");
	LoadTranslations("gokz-common.phrases");
	LoadTranslations("gokz-spec.phrases");
	
	RegisterCommands();
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3], int &weapon, int &subtype, int &cmdnum, int &tickcount, int &seed, int mouse[2])
{
	// A toggled crouch can't be turned off while spectating, as the crouch key opens the map overview.
	// At this duck speed the client ignores the crouch too, and spawning resets it.
	if (buttons & IN_DUCK && GetClientTeam(client) == CS_TEAM_SPECTATOR)
	{
		SetEntPropFloat(client, Prop_Send, "m_flDuckSpeed", 0.0);
	}
	return Plugin_Continue;
}



// =====[ CLIENT EVENTS ]=====

static int gI_HeldWeaponSlot[MAXPLAYERS + 1];

public void OnClientPutInServer(int client)
{
	gI_HeldWeaponSlot[client] = -1;
}

public void OnPlayerRunCmdPost(int client, int buttons, int impulse, const float vel[3], const float angles[3], int weapon, int subtype, int cmdnum, int tickcount, int seed, const int mouse[2])
{
	if (IsPlayerAlive(client))
	{
		gI_HeldWeaponSlot[client] = GetActiveWeaponSlot(client);
	}
}

public void GOKZ_OnJoinTeam(int client, int team)
{
	gB_FreeLookLocked[client] = false;

	// Joining a team respawns the player with new weapons, so select the held one again by its slot
	if (team == CS_TEAM_SPECTATOR || IsFakeClient(client) || gI_HeldWeaponSlot[client] == -1)
	{
		return;
	}
	int weapon = GetPlayerWeaponSlot(client, gI_HeldWeaponSlot[client]);
	if (weapon != -1)
	{
		char classname[64];
		GetEntityClassname(weapon, classname, sizeof(classname));
		FakeClientCommand(client, "use %s", classname);
	}
}

static int GetActiveWeaponSlot(int client)
{
	int activeWeapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
	if (activeWeapon == -1)
	{
		return -1;
	}
	for (int slot = CS_SLOT_PRIMARY; slot <= CS_SLOT_C4; slot++)
	{
		if (GetPlayerWeaponSlot(client, slot) == activeWeapon)
		{
			return slot;
		}
	}
	return -1;
}



// =====[ SPEC MENU ]=====

int DisplaySpecMenu(int client, bool useFilter = false, char[] filter = "")
{
	Menu menu = new Menu(MenuHandler_Spec);
	menu.SetTitle("%T", "Spec Menu - Title", client);
	int menuItems = SpecMenuAddItems(client, menu, useFilter, filter);
	if (menuItems == 0 || menuItems == 1)
	{
		delete menu;
	}
	else
	{
		menu.Display(client, MENU_TIME_FOREVER);
	}
	return menuItems;
}

bool Spectate(int client)
{
	if (!CanSpectate(client))
	{
		return false;
	}
	
	GOKZ_JoinTeam(client, CS_TEAM_SPECTATOR);
	gB_FreeLookLocked[client] = false;

	// Put player in free look mode and apply according movetype
	SetEntProp(client, Prop_Send, "m_iObserverMode", 6);
	SetEntityMoveType(client, MOVETYPE_OBSERVER);	
	// Joining with nobody alive sets this, and the next player to spawn would then be spectated.
	SetEntProp(client, Prop_Data, "m_bForcedObserverMode", false);
	return true;
}

// Returns whether change to spectating the target was successful
bool SpectatePlayer(int client, int target, bool printMessage = true)
{
	if (!CanSpectate(client))
	{
		return false;
	}
	
	if (target == client)
	{
		Spectate(client);
		return true;
	}
	else if (!IsPlayerAlive(target))
	{
		if (printMessage)
		{
			GOKZ_PrintToChat(client, true, "%t", "Spectate Failure (Dead)");
			GOKZ_PlayErrorSound(client);
		}
		return false;
	}
	
	GOKZ_JoinTeam(client, CS_TEAM_SPECTATOR);
	gB_FreeLookLocked[client] = false;
	SetEntProp(client, Prop_Send, "m_iObserverMode", 4);
	SetEntPropEnt(client, Prop_Send, "m_hObserverTarget", target);
	
	return true;
}

bool CanSpectate(int client)
{
	return !IsPlayerAlive(client) || GOKZ_GetPaused(client) || GOKZ_GetCanPause(client);
}

bool IsFreeLookLocked(int client)
{
	// Other plugins can also make the client watch a player, such as a replay bot.
	if (IsValidClient(client) && GetObserverMode(client) != ObsMode_Roaming)
	{
		gB_FreeLookLocked[client] = false;
	}
	return gB_FreeLookLocked[client];
}

// Returns whether the client is a spectator with no living players to watch.
// Leaving free look would then put them in a fixed camera they can't get out of.
bool HasNobodyToSpectate(int client)
{
	if (!IsValidClient(client) || GetClientTeam(client) != CS_TEAM_SPECTATOR)
	{
		return false;
	}
	for (int i = 1; i <= MaxClients; i++)
	{
		if (IsClientInGame(i) && IsPlayerAlive(i))
		{
			return false;
		}
	}
	return true;
}

public int MenuHandler_Spec(Menu menu, MenuAction action, int param1, int param2)
{
	if (action == MenuAction_Select)
	{
		char info[16];
		menu.GetItem(param2, info, sizeof(info));
		int target = GetClientOfUserId(StringToInt(info));
		
		if (!IsValidClient(target))
		{
			GOKZ_PrintToChat(param1, true, "%t", "Player No Longer Valid");
			GOKZ_PlayErrorSound(param1);
			DisplaySpecMenu(param1);
		}
		else if (!SpectatePlayer(param1, target))
		{
			DisplaySpecMenu(param1);
		}
	}
	else if (action == MenuAction_End)
	{
		delete menu;
	}
	return 0;
}

// Returns number of items added to the menu
int SpecMenuAddItems(int client, Menu menu, bool useFilter, char[] filter)
{
	char display[MAX_NAME_LENGTH + 4];
	int targetCount = 0;	
	int latestResult;

	for (int i = 1; i <= MaxClients; i++)
	{
		if (!IsClientInGame(i) || !IsPlayerAlive(i) || i == client)
		{
			continue;
		}
		if (useFilter)
		{	
			FormatEx(display, sizeof(display), "%N", i);		
			if (StrContains(display, filter, false) != -1) 
			{
				if (IsFakeClient(i))
				{
					FormatEx(display, sizeof(display), "BOT %N", i);
				}
			}
			else // If it doesn't fit the filter, move on
			{
				continue;
			}
		}
		else
		{
			if (IsFakeClient(i))
			{
				FormatEx(display, sizeof(display), "BOT %N", i);
			}
			else
			{
				FormatEx(display, sizeof(display), "%N", i);
			}
		}
		latestResult = i;
		menu.AddItem(IntToStringEx(GetClientUserId(i)), display, ITEMDRAW_DEFAULT);
		targetCount++;
	}
	// The only spectate-able player is the latest result, this happens when the player issuing the command also fits in the filter
	if (targetCount == 1)
	{
		SpectatePlayer(client, latestResult);
	}
	
	return targetCount;
}



// =====[ COMMANDS ]=====

void RegisterCommands()
{
	RegConsoleCmd("sm_spec", CommandSpec, "[KZ] Spectate another player. Usage: !spec <player>");
	RegConsoleCmd("sm_specs", CommandSpecs, "[KZ] List currently spectating players in chat.");
	RegConsoleCmd("sm_speclist", CommandSpecs, "[KZ] List currently spectating players in chat.");
	AddCommandListener(CommandSpecMode, "spec_mode");
	AddCommandListener(CommandSpecPlayer, "spec_player");
	AddCommandListener(CommandSpecPlayer, "spec_next");
	AddCommandListener(CommandSpecPlayer, "spec_prev");
}

// Sent by the jump key and the scroll wheel while spectating
public Action CommandSpecMode(int client, const char[] command, int argc)
{
	if (IsFreeLookLocked(client))
	{
		return Plugin_Handled;
	}
	if (HasNobodyToSpectate(client))
	{
		Spectate(client);
		return Plugin_Handled;
	}
	return Plugin_Continue;
}

// Sent by the number keys, arrow keys and mouse buttons while spectating
public Action CommandSpecPlayer(int client, const char[] command, int argc)
{
	return IsFreeLookLocked(client) || HasNobodyToSpectate(client) ? Plugin_Handled : Plugin_Continue;
}

public Action CommandSpec(int client, int args)
{
	// If no arguments, display the spec menu
	if (args < 1)
	{
		if (DisplaySpecMenu(client) == 0)
		{
			// No targets, so just join spec
			Spectate(client);
		}
	}
	// Otherwise try to spectate the player
	else
	{
		char specifiedPlayer[MAX_NAME_LENGTH];
		GetCmdArg(1, specifiedPlayer, sizeof(specifiedPlayer));

		// The target filter below rejects a client who is already spectating.
		if (StrEqual(specifiedPlayer, "@me"))
		{
			gB_FreeLookLocked[client] = Spectate(client);
			return Plugin_Handled;
		}

		char targetName[MAX_TARGET_LENGTH];
		int targetList[1], targetCount;
		bool tnIsML;
		int flags = COMMAND_FILTER_NO_MULTI | COMMAND_FILTER_NO_IMMUNITY | COMMAND_FILTER_ALIVE;

		if ((targetCount = ProcessTargetString(
			specifiedPlayer,
			client, 
			targetList, 
			1, 
			flags,
			targetName,
			sizeof(targetName),
			tnIsML)) == 1)
		{
			SpectatePlayer(client, targetList[0]);
		}
		else if (targetCount == COMMAND_TARGET_AMBIGUOUS)
		{
			DisplaySpecMenu(client, true, specifiedPlayer);
		}
		else
		{
			ReplyToTargetError(client, targetCount);
		}
		
	}
	return Plugin_Handled;
}

public Action CommandSpecs(int client, int args)
{
	int specs = 0;
	char specNames[1024];
	
	int target = IsPlayerAlive(client) ? client : GetObserverTarget(client);
	int targetSpecs = 0;
	char targetSpecNames[1024];
	
	for (int i = 1; i <= MaxClients; i++)
	{
		if (IsClientInGame(i) && !IsFakeClient(i) && IsSpectating(i))
		{
			specs++;
			if (specs == 1)
			{
				FormatEx(specNames, sizeof(specNames), "{lime}%N", i);
			}
			else
			{
				Format(specNames, sizeof(specNames), "%s{grey}, {lime}%N", specNames, i);
			}
			
			if (target != -1 && GetObserverTarget(i) == target)
			{
				targetSpecs++;
				if (targetSpecs == 1)
				{
					FormatEx(targetSpecNames, sizeof(targetSpecNames), "{lime}%N", i);
				}
				else
				{
					Format(targetSpecNames, sizeof(targetSpecNames), "%s{grey}, {lime}%N", targetSpecNames, i);
				}
			}
		}
	}
	
	if (specs == 0)
	{
		GOKZ_PrintToChat(client, true, "%t", "Spectator List (None)");
	}
	else
	{
		GOKZ_PrintToChat(client, true, "%t", "Spectator List", specs, specNames);
		if (target == -1)
		{
			// No target in free-look.
			return Plugin_Handled;
		}
		if (targetSpecs == 0)
		{
			GOKZ_PrintToChat(client, false, "%t", "Target Spectator List (None)", target);
		}
		else
		{
			GOKZ_PrintToChat(client, false, "%t", "Target Spectator List", target, targetSpecs, targetSpecNames);
		}
	}
	return Plugin_Handled;
} 