/*
	gokz-globalbroadcast Plugin Include

	Website: https://github.com/KZGlobalTeam/gokz
*/

#if defined _gokz_globalbroadcast_included_
#endinput
#endif
#define _gokz_globalbroadcast_included_



// =====[ NATIVES ]=====

/**
 * Broadcasts a global record or top time to all players in chat, with the world
 * record sound for records. For a player on the server.
 *
 * @param prefix		Chat prefix, or an empty string to use the server's own.
 * @param client		Client index of the player.
 * @param course		Course number e.g. 0=main, 1='bonus1' etc.
 * @param mode			Movement mode of the run.
 * @param timeType		Type of the run i.e. NUB or PRO.
 * @param rank			Ranking within the same time type.
 * @param rankOverall	Overall (NUB and PRO) ranking (0 if not ranked high enough).
 * @error				Client is not connected.
 */
native void GOKZ_GB_BroadcastTopTime(const char[] prefix, int client, int course, int mode, int timeType, int rank, int rankOverall);

/**
 * Same as GOKZ_GB_BroadcastTopTime, for a player who isn't on the server.
 *
 * @param prefix		Chat prefix, or an empty string to use the server's own.
 * @param name			Name of the player.
 * @param course		Course number e.g. 0=main, 1='bonus1' etc.
 * @param mode			Movement mode of the run.
 * @param timeType		Type of the run i.e. NUB or PRO.
 * @param rank			Ranking within the same time type.
 * @param rankOverall	Overall (NUB and PRO) ranking (0 if not ranked high enough).
 */
native void GOKZ_GB_BroadcastTopTimeByName(const char[] prefix, const char[] name, int course, int mode, int timeType, int rank, int rankOverall);



// =====[ DEPENDENCY ]=====

public SharedPlugin __pl_gokz_globalbroadcast =
{
	name = "gokz-globalbroadcast",
	file = "gokz-globalbroadcast.smx",
	#if defined REQUIRE_PLUGIN
	required = 1,
	#else
	required = 0,
	#endif
};

#if !defined REQUIRE_PLUGIN
public void __pl_gokz_globalbroadcast_SetNTVOptional()
{
	MarkNativeAsOptional("GOKZ_GB_BroadcastTopTime");
	MarkNativeAsOptional("GOKZ_GB_BroadcastTopTimeByName");
}
#endif
