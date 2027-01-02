#include <sourcemod>

#include <cstrike>

#include <gokz/core>
#include <gokz/srs>

#undef REQUIRE_EXTENSIONS
#undef REQUIRE_PLUGIN
#include <gokz/hud>
#include <gokz/replays>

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


static int gI_HeldWeaponSlot[MAXPLAYERS + 1];

#define FREE_LOOK_MAX_MOVE 128.0 // Moving farther than this in one command means the camera was teleported
#define STANDING_EYE_HEIGHT 64.0
#define SF_TRIGGER_ALLOW_CLIENTS 0x01
#define SF_TRIGGER_ALLOW_ALL 0x40
#define MENU_SELECT_SOUND "buttons/button14.wav" // SourceMod precaches this for its own menus
#define ITEM_INFO_RESUME "resume"
#define ITEM_INFO_SPAWN "spawn"
#define ITEM_INFO_TELEPORTS "teleports"
#define ITEM_INFO_SPEED "speed"
#define FREE_LOOK_TELEPORTS_OPTION_NAME "GOKZ - Freecam Teleports"
#define FREE_LOOK_TELEPORTS_OPTION_DESCRIPTION "Teleports in Freecam - 0 = Disabled, 1 = Enabled"

bool gB_GOKZHUD;
bool gB_GOKZReplays;
bool gB_FreeLookMenuShowing[MAXPLAYERS + 1];
bool gB_OldInFreeLook[MAXPLAYERS + 1];
float gF_OldEyePosition[MAXPLAYERS + 1][3];

#include "gokz-spec/climb_teleports.sp"
#include "gokz-spec/free_look_checkpoints.sp"
#include "gokz-spec/free_look_courses.sp"
#include "gokz-spec/free_look_spawn.sp"
#include "gokz-spec/free_look_speed.sp"



// =====[ PLUGIN EVENTS ]=====

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	RegPluginLibrary("gokz-spec");
	AskPluginLoad2_ClimbTeleports();
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("common.phrases");
	LoadTranslations("gokz-common.phrases");
	LoadTranslations("gokz-core.phrases");
	LoadTranslations("gokz-hud.phrases");
	LoadTranslations("gokz-spec.phrases");
	
	RegisterCommands();
	OnPluginStart_ClimbTeleports();
	OnPluginStart_FreeLookSpeed();
}

public void OnMapStart()
{
	OnMapStart_ClimbTeleports();
}

public void OnAllPluginsLoaded()
{
	gB_GOKZHUD = LibraryExists("gokz-hud");
	gB_GOKZReplays = LibraryExists("gokz-replays");

	TopMenu topMenu;
	if (LibraryExists("gokz-core") && ((topMenu = GOKZ_GetOptionsTopMenu()) != null))
	{
		GOKZ_OnOptionsMenuReady(topMenu);
	}

	for (int client = 1; client <= MaxClients; client++)
	{
		if (IsClientInGame(client))
		{
			OnClientPutInServer(client);
		}
	}
}

public void OnLibraryAdded(const char[] name)
{
	gB_GOKZHUD = gB_GOKZHUD || StrEqual(name, "gokz-hud");
	gB_GOKZReplays = gB_GOKZReplays || StrEqual(name, "gokz-replays");
}

public void OnLibraryRemoved(const char[] name)
{
	gB_GOKZHUD = gB_GOKZHUD && !StrEqual(name, "gokz-hud");
	gB_GOKZReplays = gB_GOKZReplays && !StrEqual(name, "gokz-replays");
}

public void OnClientPutInServer(int client)
{
	gI_HeldWeaponSlot[client] = -1;
	gB_FreeLookMenuShowing[client] = false;
	gB_OldInFreeLook[client] = false;
	OnClientPutInServer_FreeLookCheckpoints(client);
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3], int &weapon, int &subtype, int &cmdnum, int &tickcount, int &seed, int mouse[2])
{
	// A toggled crouch can't be turned off while spectating, as the crouch key opens the map overview.
	// At this duck speed the client ignores the crouch too, and spawning resets it.
	if (buttons & IN_DUCK && GetClientTeam(client) == CS_TEAM_SPECTATOR)
	{
		SetEntPropFloat(client, Prop_Send, "m_flDuckSpeed", 0.0);
	}
	// Watching a crouched player in first person leaves this set, which slows the camera.
	if (GetObserverMode(client) == ObsMode_Roaming && GetEntityFlags(client) & FL_DUCKING && GetEntPropFloat(client, Prop_Send, "m_flDuckAmount") == 0.0)
	{
		SetEntityFlags(client, GetEntityFlags(client) & ~FL_DUCKING);
	}
	OnPlayerRunCmd_FreeLookSpeed(client);
	return Plugin_Continue;
}

public void OnPlayerRunCmdPost(int client, int buttons, int impulse, const float vel[3], const float angles[3], int weapon, int subtype, int cmdnum, int tickcount, int seed, const int mouse[2])
{
	if (IsPlayerAlive(client))
	{
		gI_HeldWeaponSlot[client] = GetActiveWeaponSlot(client);
	}

	OnPlayerRunCmdPost_FreeLookSpeed();
	if (IsFakeClient(client))
	{
		return;
	}

	if (GetObserverMode(client) != ObsMode_Roaming)
	{
		if (gB_OldInFreeLook[client])
		{
			gB_OldInFreeLook[client] = false;
			CloseFreeLookMenu(client);
		}
		return;
	}

	if (!gB_OldInFreeLook[client])
	{
		ReplicateFreeLookSpeed(client);
	}
	else if (GOKZ_GetOption(client, FREE_LOOK_TELEPORTS_OPTION_NAME))
	{
		FollowTeleports(client);
	}
	GetClientEyePosition(client, gF_OldEyePosition[client]);
	gB_OldInFreeLook[client] = true;

	if (cmdnum % 6 == 5)
	{
		UpdateFreeLookMenu(client);
	}
}

public void GOKZ_OnJoinTeam(int client, int team)
{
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

public void GOKZ_OnOptionsMenuReady(TopMenu topMenu)
{
	GOKZ_RegisterOption(FREE_LOOK_TELEPORTS_OPTION_NAME, FREE_LOOK_TELEPORTS_OPTION_DESCRIPTION, OptionType_Int, 0, 0, 1);
	RegisterFreeLookSpeedOption();
}

public void GOKZ_OnOptionChanged(int client, const char[] option, any newValue)
{
	if (StrEqual(option, FREE_LOOK_TELEPORTS_OPTION_NAME))
	{
		GOKZ_PrintToChat(client, true, "%t", newValue ? "Option - Freecam Teleports - Enable" : "Option - Freecam Teleports - Disable");
		RefreshFreeLookMenu(client);
	}
	else if (StrEqual(option, FREE_LOOK_SPEED_OPTION_NAME))
	{
		char speed[8];
		GetFreeLookSpeedName(client, speed, sizeof(speed));
		GOKZ_PrintToChat(client, true, "%t", "Option - Freecam Speed", speed);
		// Everyone else gets it when they enter free look.
		if (gB_OldInFreeLook[client])
		{
			ReplicateFreeLookSpeed(client);
		}
		RefreshFreeLookMenu(client);
	}
	else if (StrEqual(option, gC_HUDOptionNames[HUDOption_TPMenu]) && newValue == TPMenu_Disabled)
	{
		CloseFreeLookMenu(client);
	}
	else if (StrEqual(option, gC_HUDOptionNames[HUDOption_TPMenu]) || StrEqual(option, gC_HUDOptionNames[HUDOption_DynamicMenu]))
	{
		RefreshFreeLookMenu(client);
	}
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
	SetEntProp(client, Prop_Send, "m_iObserverMode", 4);
	SetEntPropEnt(client, Prop_Send, "m_hObserverTarget", target);
	
	return true;
}

bool CanSpectate(int client)
{
	return !IsPlayerAlive(client) || GOKZ_GetPaused(client) || GOKZ_GetCanPause(client);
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



// =====[ FREE LOOK MENU ]=====

void UpdateFreeLookMenu(int client)
{
	if (gB_FreeLookMenuShowing[client])
	{
		return;
	}
	// Players who turned off the teleport menu don't get this one either.
	if (gB_GOKZHUD && GOKZ_HUD_GetOption(client, HUDOption_TPMenu) == TPMenu_Disabled)
	{
		return;
	}
	// The HUD plugin's menus can be replaced, but any other menu has to close first.
	if (GetClientMenu(client) != MenuSource_None && !(gB_GOKZHUD && GOKZ_HUD_GetMenuShowing(client)))
	{
		return;
	}
	// A player controlling a replay bot keeps the replay controls in free look.
	if (gB_GOKZReplays && GOKZ_RP_UpdateReplayControlMenu(client))
	{
		return;
	}
	DisplayFreeLookMenu(client);
}

void RefreshFreeLookMenu(int client)
{
	if (gB_FreeLookMenuShowing[client])
	{
		DisplayFreeLookMenu(client);
	}
}

// Follows the layout of the teleport menu, except that the simple one can also undo
void DisplayFreeLookMenu(int client)
{
	Menu menu = new Menu(MenuHandler_FreeLook);
	menu.OptionFlags = MENUFLAG_NO_SOUND;
	menu.Pagination = MENU_NO_PAGINATION;
	menu.ExitButton = false;
	menu.SetTitle("%T", "Freecam Menu - Title", client);

	AddFreeLookMenuItem(client, menu, "sm_checkpoint", "TP Menu - Checkpoint", _, GetFreeLookCheckpointCount(client));
	AddFreeLookMenuItem(client, menu, "sm_gocheck", "TP Menu - Teleport", HasFreeLookCheckpoint(client, 0), GetFreeLookTeleportCount(client));
	if (gB_GOKZHUD && GOKZ_HUD_GetOption(client, HUDOption_TPMenu) == TPMenu_Advanced)
	{
		AddFreeLookMenuItem(client, menu, "sm_prev", "TP Menu - Prev CP", HasFreeLookCheckpoint(client, -1));
		AddFreeLookMenuItem(client, menu, "sm_next", "TP Menu - Next CP", HasFreeLookCheckpoint(client, 1));
	}
	AddFreeLookMenuItem(client, menu, "sm_undo", "TP Menu - Undo TP", CanUndoFreeLookTeleport(client));
	AddFreeLookMenuItem(client, menu, ITEM_INFO_RESUME, "TP Menu - Resume");

	char display[64], speed[8];
	// An empty item would take up a number, so the blank line before the settings is part of this one.
	FormatEx(display, sizeof(display), "%T\n ", "Freecam Menu - Spawn Here", client);
	menu.AddItem(ITEM_INFO_SPAWN, display);

	GetFreeLookSpeedName(client, speed, sizeof(speed));
	FormatEx(display, sizeof(display), "%T - %s", "Freecam Menu - Speed", client, speed);
	menu.AddItem(ITEM_INFO_SPEED, display);

	FormatEx(display, sizeof(display), "%T - %T",
		"Freecam Menu - Teleports", client,
		GOKZ_GetOption(client, FREE_LOOK_TELEPORTS_OPTION_NAME) ? "Options Menu - Enabled" : "Options Menu - Disabled", client);
	menu.AddItem(ITEM_INFO_TELEPORTS, display);

	// Displaying this over an older copy of itself cancels that one, which clears the flag.
	menu.Display(client, MENU_TIME_FOREVER);
	gB_FreeLookMenuShowing[client] = true;
}

void AddFreeLookMenuItem(int client, Menu menu, const char[] info, const char[] phrase, bool available = true, int count = -1)
{
	char display[64];
	FormatEx(display, sizeof(display), "%T", phrase, client);
	if (count != -1)
	{
		Format(display, sizeof(display), "%s #%d", display, count);
	}
	bool alwaysEnabled = gB_GOKZHUD && GOKZ_HUD_GetOption(client, HUDOption_DynamicMenu) == DynamicMenu_Disabled;
	menu.AddItem(info, display, available || alwaysEnabled ? ITEMDRAW_DEFAULT : ITEMDRAW_DISABLED);
}

public int MenuHandler_FreeLook(Menu menu, MenuAction action, int param1, int param2)
{
	if (action == MenuAction_Select)
	{
		gB_FreeLookMenuShowing[param1] = false;
		// The menu is still open until the first command after leaving free look.
		if (GetObserverMode(param1) != ObsMode_Roaming)
		{
			return 0;
		}

		char info[16];
		menu.GetItem(param2, info, sizeof(info));
		if (StrEqual(info, ITEM_INFO_RESUME))
		{
			GOKZ_RespawnPlayer(param1);
		}
		else if (StrEqual(info, ITEM_INFO_SPAWN))
		{
			SpawnAtCamera(param1);
		}
		else if (StrEqual(info, ITEM_INFO_TELEPORTS))
		{
			EmitSoundToClient(param1, MENU_SELECT_SOUND);
			GOKZ_CycleOption(param1, FREE_LOOK_TELEPORTS_OPTION_NAME);
		}
		else if (StrEqual(info, ITEM_INFO_SPEED))
		{
			EmitSoundToClient(param1, MENU_SELECT_SOUND);
			GOKZ_CycleOption(param1, FREE_LOOK_SPEED_OPTION_NAME);
		}
		else
		{
			RunFreeLookCheckpointCommand(param1, info);
		}
	}
	else if (action == MenuAction_Cancel)
	{
		gB_FreeLookMenuShowing[param1] = false;
	}
	else if (action == MenuAction_End)
	{
		delete menu;
	}
	return 0;
}

void CloseFreeLookMenu(int client)
{
	if (!gB_FreeLookMenuShowing[client])
	{
		return;
	}
	// Cancelling a menu doesn't remove it from the client's screen, so replace it with an empty panel first.
	Panel panel = new Panel();
	panel.Send(client, PanelHandler_Empty, 1);
	delete panel;
	CancelClientMenu(client);
}

public int PanelHandler_Empty(Menu menu, MenuAction action, int param1, int param2)
{
	return 0;
}



// =====[ FREE LOOK TELEPORTS ]=====

// Triggers ignore spectators, so look for teleports the camera entered since the last command.
void FollowTeleports(int client)
{
	float eyePosition[3];
	GetClientEyePosition(client, eyePosition);
	float distance = GetVectorDistance(gF_OldEyePosition[client], eyePosition);
	if (distance == 0.0 || distance > FREE_LOOK_MAX_MOVE)
	{
		return;
	}

	ArrayList teleports = new ArrayList();
	TR_EnumerateEntities(gF_OldEyePosition[client], eyePosition, PARTITION_TRIGGER_EDICTS, RayType_EndPoint, AddEnteredTeleport, teleports);
	if (teleports.Length > 0)
	{
		SaveFreeLookUndo(client);
		FollowTeleport(client, teleports.Get(0));

		// Some teleports lead into another one that sends the player on. Only follow one more, as they can also loop.
		teleports.Clear();
		GetClientEyePosition(client, eyePosition);
		TR_EnumerateEntities(eyePosition, eyePosition, PARTITION_TRIGGER_EDICTS, RayType_EndPoint, AddOccupiedTeleport, teleports);
		if (teleports.Length > 0)
		{
			FollowTeleport(client, teleports.Get(0));
		}
		RefreshFreeLookMenu(client);
	}
	delete teleports;
}

// Leaves out teleports the camera was already in, or it could get stuck teleporting to inside one.
public bool AddEnteredTeleport(int entity, ArrayList teleports)
{
	if (CanFollowTeleport(entity))
	{
		TR_ClipCurrentRayToEntity(MASK_ALL, entity);
		if (TR_DidHit() && !TR_StartSolid())
		{
			teleports.Push(entity);
		}
	}
	return true;
}

public bool AddOccupiedTeleport(int entity, ArrayList teleports)
{
	if (CanFollowTeleport(entity))
	{
		TR_ClipCurrentRayToEntity(MASK_ALL, entity);
		if (TR_StartSolid())
		{
			teleports.Push(entity);
		}
	}
	return true;
}

bool CanFollowTeleport(int entity)
{
	char classname[32], destination[64];
	GetEntityClassname(entity, classname, sizeof(classname));
	bool isTeleport = StrEqual(classname, "trigger_teleport")
		|| StrEqual(classname, "trigger_multiple") && GetClimbTeleportDestination(entity, destination, sizeof(destination));
	// Filtered teleports are mostly for players who touched something else first, such as a bhop block.
	return isTeleport
		&& GetEntProp(entity, Prop_Data, "m_spawnflags") & (SF_TRIGGER_ALLOW_CLIENTS | SF_TRIGGER_ALLOW_ALL)
		&& GetEntPropEnt(entity, Prop_Data, "m_hFilter") == -1;
}

void FollowTeleport(int client, int teleport)
{
	char name[64];
	bool isClimbTeleport = GetClimbTeleportDestination(teleport, name, sizeof(name));
	if (!isClimbTeleport)
	{
		GetEntPropString(teleport, Prop_Data, "m_target", name, sizeof(name));
	}
	int destination = FindEntityByTargetname(name);
	if (destination == -1)
	{
		return;
	}
	float origin[3];
	GetEntityAbsOrigin(destination, origin);

	// With a landmark, the teleport keeps the offset from it and the view angles.
	int landmark = -1;
	if (!isClimbTeleport)
	{
		GetEntPropString(teleport, Prop_Data, "m_iLandmark", name, sizeof(name));
		landmark = FindEntityByTargetname(name);
	}
	if (landmark != -1)
	{
		float clientOrigin[3], landmarkOrigin[3];
		GetClientAbsOrigin(client, clientOrigin);
		GetEntityAbsOrigin(landmark, landmarkOrigin);
		AddVectors(origin, clientOrigin, origin);
		SubtractVectors(origin, landmarkOrigin, origin);
		TeleportEntity(client, origin, NULL_VECTOR, NULL_VECTOR);
		return;
	}

	RaiseToEyeHeight(client, origin);
	float angles[3];
	GetEntPropVector(destination, Prop_Data, "m_angAbsRotation", angles);
	TeleportEntity(client, origin, angles, view_as<float>({0.0, 0.0, 0.0}));
}

// Spectators see from much lower than players do, so this puts the camera where a standing player's eyes would be.
void RaiseToEyeHeight(int client, float origin[3])
{
	origin[2] += STANDING_EYE_HEIGHT - GetEntPropFloat(client, Prop_Send, "m_vecViewOffset[2]");
}

// Maps don't always match the case of the names they refer to, and the game accepts that.
int FindEntityByTargetname(const char[] name)
{
	if (name[0] == '\0')
	{
		return -1;
	}
	char entityName[64];
	int entity = -1;
	while ((entity = FindEntityByClassname(entity, "*")) != -1)
	{
		GetEntityName(entity, entityName, sizeof(entityName));
		if (StrEqual(entityName, name, false))
		{
			return entity;
		}
	}
	return -1;
}



// =====[ COMMANDS ]=====

void RegisterCommands()
{
	RegConsoleCmd("sm_spec", CommandSpec, "[KZ] Spectate another player. Usage: !spec <player>");
	RegConsoleCmd("sm_specs", CommandSpecs, "[KZ] List currently spectating players in chat.");
	RegConsoleCmd("sm_speclist", CommandSpecs, "[KZ] List currently spectating players in chat.");
	RegConsoleCmd("sm_spectp", CommandSpecTP, "[KZ] Toggle whether teleports work in freecam.");
	RegConsoleCmd("sm_specspeed", CommandSpecSpeed, "[KZ] Change how fast you fly in freecam.");
	RegConsoleCmd("sm_specspawn", CommandSpecSpawn, "[KZ] Spawn where the camera is in freecam.");
	AddCommandListener(CommandFreeLookCheckpoint, "sm_checkpoint");
	AddCommandListener(CommandFreeLookCheckpoint, "sm_gocheck");
	AddCommandListener(CommandFreeLookCheckpoint, "sm_prev");
	AddCommandListener(CommandFreeLookCheckpoint, "sm_next");
	AddCommandListener(CommandFreeLookCheckpoint, "sm_undo");
	AddCommandListener(CommandFreeLookStart, "sm_start");
	AddCommandListener(CommandFreeLookMain, "sm_main");
	AddCommandListener(CommandFreeLookMain, "sm_m");
	AddCommandListener(CommandFreeLookBonus, "sm_bonus");
	AddCommandListener(CommandFreeLookBonus, "sm_b");
	AddCommandListener(CommandFreeLookEnd, "sm_end");
	AddCommandListener(CommandSpecMode, "spec_mode");
	AddCommandListener(CommandSpecPlayer, "spec_player");
	AddCommandListener(CommandSpecNext, "spec_next");
	AddCommandListener(CommandSpecNext, "spec_prev");
}

// Sent by the jump key and the scroll wheel while spectating
public Action CommandSpecMode(int client, const char[] command, int argc)
{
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
	return HasNobodyToSpectate(client) ? Plugin_Handled : Plugin_Continue;
}

// Sent by the arrow keys and mouse buttons instead when the client's player list has nobody to pick
public Action CommandSpecNext(int client, const char[] command, int argc)
{
	if (HasNobodyToSpectate(client))
	{
		return Plugin_Handled;
	}
	// The game picks the next player but stays in free look, so switch to first person for it.
	if (IsValidClient(client) && GetObserverMode(client) == ObsMode_Roaming)
	{
		SetEntProp(client, Prop_Send, "m_iObserverMode", 4);
	}
	return Plugin_Continue;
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
			Spectate(client);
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

public Action CommandSpecTP(int client, int args)
{
	GOKZ_CycleOption(client, FREE_LOOK_TELEPORTS_OPTION_NAME);
	return Plugin_Handled;
}

public Action CommandSpecSpeed(int client, int args)
{
	GOKZ_CycleOption(client, FREE_LOOK_SPEED_OPTION_NAME);
	return Plugin_Handled;
}

public Action CommandSpecSpawn(int client, int args)
{
	SpawnAtCamera(client);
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