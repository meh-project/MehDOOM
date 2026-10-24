// Run the actual status-bar responder, sequence matcher and power-up grants.
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_cheat.c"
#include "../reference/chocolate-doom/src/doom/d_englsh.h"

#define NUMWEAPONS 9
#define NUMAMMO 4
#define NUMCARDS 6
#define INVULNTICS (30 * 35)
#define INVISTICS (60 * 35)
#define IRONTICS (60 * 35)
#define INFRATICS (120 * 35)
#define MAXHEALTH 100
#define MF_SHADOW 0x40000
#define CF_NOCLIP 1
#define CF_GODMODE 2
#define AM_MSGHEADER 0x10000
#define AM_MSGENTERED 0x10001
#define AM_MSGEXITED 0x10002
#define ST_MSGWIDTH 256
#define DEH_String(s) (s)
#define M_snprintf snprintf
enum { ev_keyup, ev_keydown, sk_nightmare = 4, wp_chainsaw = 7 };
enum { doom, doom2, commercial = 2, exe_doom_1_8 = 1, exe_ultimate = 2, exe_chex = 3 };
enum { pw_invulnerability, pw_strength, pw_invisibility, pw_ironfeet, pw_allmap, pw_infrared };
enum { mus_e1m1 = 1, mus_runnin = 33 };
typedef struct { int health, flags; uint32_t angle, x, y; } mobj_t;
typedef struct {
	int cheats, health, armorpoints, armortype, powers[6], weaponowned[9], ammo[4], maxammo[4], cards[6];
	mobj_t *mo; const char *message;
} player_t;
typedef struct { int type, data1, data2; } event_t;
static player_t players[1], *plyr = &players[0];
static int netgame, gameskill, gamemode, logical_gamemission, gameversion = exe_ultimate, st_firsttime, consoleplayer;
static int deh_god_mode_health = 100, deh_idfa_armor = 200, deh_idfa_armor_class = 2, deh_idkfa_armor = 200, deh_idkfa_armor_class = 2;
static int requested_music, warp_episode, warp_map;
static void S_ChangeMusic(int music, int looping) { requested_music = music > 0 && music < 68 ? music : -1; (void)looping; }
static void G_DeferedInitNew(int skill, int episode, int map) { warp_episode = episode; warp_map = map; (void)skill; }
#include "power-reference.inc"
#include "cheat-reference.inc"

static void emit(int mode, int key)
{
	printf("%d %d %d %d %d %d", mode, key, plyr->cheats, plyr->health, plyr->armorpoints, plyr->armortype);
	for (int i = 0; i < 6; i++) printf(" %d", plyr->powers[i]);
	for (int i = 0; i < 9; i++) printf(" %d", plyr->weaponowned[i]);
	for (int i = 0; i < 4; i++) printf(" %d", plyr->ammo[i]);
	for (int i = 0; i < 6; i++) printf(" %d", plyr->cards[i]);
	if (plyr->message && !strcmp(plyr->message, STSTR_NOMUS)) requested_music = -1;
	printf(" %d %d %d\n", requested_music, warp_episode, warp_map);
}

static void enter(int mode, const char *text)
{
	for (const char *p = text; *p; p++) {
		requested_music = warp_episode = warp_map = 0; plyr->message = NULL;
		event_t ev = {ev_keydown, *p, *p}; ST_Responder(&ev); emit(mode, *p);
	}
}

int main(void)
{
	const char *codes[] = {"iiddqd", "iddqd", "iddqd", "idfa", "idkfa", "idspispopd", "idclip", "idspispopd", "idclip", "idbehold", "idbeholdv", "idbeholdv", "idbeholds", "idbeholds", "idbeholdi", "idbeholdi", "idbeholdr", "idbeholdr", "idbeholda", "idbeholda", "idbeholdl", "idbeholdl", "idchoppers", "idmypos", "iddxqd", "iddqd"};
	for (int mode = 0; mode < 8; mode++) {
		memset(plyr, 0, sizeof(*plyr)); mobj_t mo = {0}; plyr->mo = &mo;
		plyr->health = mode & 4 ? 200 : 25; plyr->weaponowned[0] = plyr->weaponowned[1] = 1; plyr->ammo[0] = 50;
		int caps[] = {200, 50, 300, 50}; for (int i = 0; i < 4; i++) plyr->maxammo[i] = caps[i] * (mode & 4 ? 2 : 1);
		gameskill = mode & 2 ? sk_nightmare : 2; gamemode = mode & 1 ? commercial : 0; logical_gamemission = mode & 1 ? doom2 : doom;
		// Reset matcher state between independent games, including malformed prefixes.
		event_t reset = {ev_keydown, '?', '?'}; for (int i = 0; i < 3; i++) ST_Responder(&reset);
		for (unsigned c = 0; c < sizeof(codes) / sizeof(*codes); c++) enter(mode, codes[c]);
		for (int number = 0; number < 100; number++) {
			char code[16]; snprintf(code, sizeof(code), "idmus%02d", number); enter(mode, code);
			snprintf(code, sizeof(code), "idclev%02d", number); enter(mode, code);
		}
		enter(mode, "idmus1qidclev0:idmus/:idmusidclev11");
	}
	return 0;
}
