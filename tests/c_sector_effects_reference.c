// Reuse the real P_DamageMobj fixture; sector decisions and damage both run
// extracted functions from the pinned source, with no replacement damage rules.
#define main damage_reference_main
#include "c_damage_reference.c"
#undef main
#include <stdarg.h>

enum { pw_ironfeet = 1 };
static int leveltime, exited;
static void G_ExitLevel(void) { exited = 1; }
void I_Error(const char *message, ...) { (void)message; abort(); }
#include "sector-effects-reference.inc"

int main(void)
{
	const int specials[] = {4, 5, 7, 9, 11, 16};
	for (int s = 0; s < 6; s++) for (int mode = 0; mode < 16; mode++) for (int tick = 0; tick < 64; tick++) {
		memset(players, 0, sizeof(players)); player_t *p = &players[0];
		sector_t sector = {specials[s], 0}; subsector_t sub = {&sector};
		mobjinfo_t info = {100, 255, 1, 0, 2}; mobj_t victim = {0};
		victim.flags = MF_SHOOTABLE; victim.info = &info; victim.player = p;
		victim.subsector = &sub; victim.state = &states[3]; victim.z = mode & 4 ? FRACUNIT : 0;
		victim.health = p->health = mode & 8 ? 5 : 100; p->mo = &victim;
		p->powers[pw_ironfeet] = mode & 1 ? 100 : 0;
		p->powers[pw_invulnerability] = mode & 2 ? 35 : 0;
		gameskill = sk_medium; leveltime = tick; exited = 0; pain = 0;
		int seed = (s * 71 + mode * 37 + tick * 13) & 255;
		// Exercise both suit-leak decisions on damage ticks, including zero
		// after the random index wraps, and varied draws between those ticks.
		if (tick == 0) seed = 255;
		if (tick == 32) seed = 0;
		M_ClearRandom(); prndindex = seed;
		P_PlayerInSpecialSector(p);
		printf("%d %d %d %d %d %d %d %d %d %d %d\n", specials[s], mode, tick, seed,
			p->health, sector.special, p->secretcount, exited, prndindex,
			p->powers[pw_invulnerability], p->damagecount);
	}
	return 0;
}
