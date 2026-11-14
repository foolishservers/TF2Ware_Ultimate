#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>

#define PLUGIN_VERSION "1.0.2"

public Plugin myinfo =
{
	name        = "[TF2] Waiting For Players No Attack",
	author      = "Assistant",
	description = "Applies no_attack attribute and prevents PvP kills during Waiting For Players on TF2Ware Ultimate",
	version     = PLUGIN_VERSION,
	url         = ""
};

ConVar g_cvEnable;
ConVar g_cvBlockDamage;

bool g_bMapEnabled = false;

public void OnPluginStart()
{
	CreateConVar("sm_waiting_noattack_version", PLUGIN_VERSION, "TF2 Waiting No Attack Version", FCVAR_NOTIFY | FCVAR_DONTRECORD);

	g_cvEnable      = CreateConVar("sm_waiting_noattack_enable", "1", "Enable no_attack during Waiting For Players (0 = Disable, 1 = Enable)", FCVAR_NONE, true, 0.0, true, 1.0);
	g_cvBlockDamage = CreateConVar("sm_waiting_noattack_block_damage", "1", "Also block PvP damage (prevents taunt kills etc.) during Waiting For Players", FCVAR_NONE, true, 0.0, true, 1.0);

	AutoExecConfig(true, "tf2_waiting_no_attack");

	HookEvent("player_spawn", Event_PlayerSpawn);
	HookEvent("teamplay_round_start", Event_RoundStart);

	g_cvEnable.AddChangeHook(OnEnableChanged);

	UpdateMapEnabled();

	for (int client = 1; client <= MaxClients; client++)
	{
		if (IsClientInGame(client))
		{
			OnClientPutInServer(client);
		}
	}
}

public void OnPluginEnd()
{
	if (!g_bMapEnabled)
		return;

	for (int client = 1; client <= MaxClients; client++)
	{
		if (IsClientInGame(client))
		{
			RemoveNoAttack(client);
		}
	}
}

public void OnMapStart()
{
	UpdateMapEnabled();
}

void UpdateMapEnabled()
{
	char map_name[PLATFORM_MAX_PATH];
	GetCurrentMap(map_name, sizeof(map_name));
	g_bMapEnabled = (StrContains(map_name, "tf2ware_ultimate", false) != -1);
}

bool IsPluginActive()
{
	return (g_bMapEnabled && g_cvEnable.BoolValue);
}

public void OnClientPutInServer(int client)
{
	SDKHook(client, SDKHook_OnTakeDamage, Hook_OnTakeDamage);

	if (IsPluginActive() && IsWaitingForPlayers() && IsPlayerAlive(client))
	{
		ApplyNoAttack(client);
	}
}

void OnEnableChanged(ConVar convar, const char[] oldValue, const char[] newValue)
{
	if (!g_bMapEnabled)
		return;

	bool enabled = convar.BoolValue;
	bool waiting = IsWaitingForPlayers();

	for (int client = 1; client <= MaxClients; client++)
	{
		if (!IsClientInGame(client))
			continue;

		if (enabled && waiting && IsPlayerAlive(client))
		{
			ApplyNoAttack(client);
		}
		else
		{
			RemoveNoAttack(client);
		}
	}
}

void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
	if (!IsPluginActive())
		return;

	int client = GetClientOfUserId(event.GetInt("userid"));
	if (client <= 0 || !IsClientInGame(client))
		return;

	if (IsWaitingForPlayers())
	{
		ApplyNoAttack(client);
	}
	else
	{
		RemoveNoAttack(client);
	}
}

void Event_RoundStart(Event event, const char[] name, bool dontBroadcast)
{
	if (!g_bMapEnabled)
		return;

	bool apply = (g_cvEnable.BoolValue && IsWaitingForPlayers());

	for (int client = 1; client <= MaxClients; client++)
	{
		if (!IsClientInGame(client))
			continue;

		if (apply && IsPlayerAlive(client))
		{
			ApplyNoAttack(client);
		}
		else
		{
			RemoveNoAttack(client);
		}
	}
}

Action Hook_OnTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype)
{
	if (!IsPluginActive() || !g_cvBlockDamage.BoolValue)
		return Plugin_Continue;

	if (!IsWaitingForPlayers())
		return Plugin_Continue;

	// Block PvP damage (including taunt kills) while allowing self-damage/world damage
	if (attacker > 0 && attacker <= MaxClients && attacker != victim)
	{
		return Plugin_Handled;
	}

	return Plugin_Continue;
}

bool IsWaitingForPlayers()
{
	return (GameRules_GetProp("m_bInWaitingForPlayers") != 0);
}

void ApplyNoAttack(int client)
{
	if (!IsClientInGame(client))
		return;

	SetVariantString("self.AddCustomAttribute(\"no_attack\", 1, -1)");
	AcceptEntityInput(client, "RunScriptCode");
}

void RemoveNoAttack(int client)
{
	if (!IsClientInGame(client))
		return;

	SetVariantString("self.RemoveCustomAttribute(\"no_attack\")");
	AcceptEntityInput(client, "RunScriptCode");
}
