// Compare original automap wall decisions and fixed-point vector characters.
#include <stdio.h>
#include <stdint.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#define PLAYERRADIUS (16 * FRACUNIT)
#define ML_MAPPED 256
#define ML_SECRET 32
#define LINE_NEVERSEE 128
enum { pw_allmap };
typedef struct { fixed_t x, y; } mpoint_t;
typedef struct { mpoint_t a, b; } mline_t;
typedef struct { fixed_t floorheight, ceilingheight; } sector_t;
typedef struct { mpoint_t *v1, *v2; sector_t *frontsector, *backsector; int flags, special; } line_t;
static int numlines = 1, cheating, lightlev, colour = -1, character = -1, orientation, position, segment;
static line_t lines[1];
static struct { int powers[1]; } player, *plr = &player;
static void AM_drawMline(mline_t *line, int color)
{
	colour = color;
	if (character >= 0) printf("1 %d %d %d %d %d %d %d %d\n", character, orientation, position, segment++, line->a.x, line->a.y, line->b.x, line->b.y);
}
#include "automap-reference.inc"

int main(void)
{
	mpoint_t a = {0}, b = {0}; sector_t front = {0, 128 * FRACUNIT}, back;
	lines[0].v1 = &a; lines[0].v2 = &b; lines[0].frontsector = &front;
	for (cheating = 0; cheating < 3; cheating++) for (int reveal = 0; reveal < 2; reveal++)
	for (int hasback = 0; hasback < 2; hasback++) for (int flags = 0; flags < 8; flags++)
	for (int teleport = 0; teleport < 2; teleport++) for (int heights = 0; heights < 4; heights++) {
		back.floorheight = heights & 1 ? 16 * FRACUNIT : 0; back.ceilingheight = heights & 2 ? 64 * FRACUNIT : 128 * FRACUNIT;
		lines[0].backsector = hasback ? &back : NULL; lines[0].flags = (flags & 1 ? ML_MAPPED : 0) | (flags & 2 ? ML_SECRET : 0) | (flags & 4 ? LINE_NEVERSEE : 0);
		lines[0].special = teleport ? 39 : 0; plr->powers[0] = reveal; colour = -1; AM_drawWalls();
		printf("0 %d %d %d %d %d %d %d\n", cheating, reveal, hasback, flags, teleport, heights, colour);
	}
	angle_t angles[] = {0, 1, ANG45, ANG90, ANG180, UINT32_MAX};
	fixed_t positions[][2] = {{0, 0}, {100 * FRACUNIT, -100 * FRACUNIT}, {INT32_MAX - 4 * FRACUNIT, INT32_MIN + 4 * FRACUNIT}};
	for (character = 0; character < 3; character++) for (orientation = 0; orientation < 6; orientation++) for (position = 0; position < 3; position++) {
		segment = 0;
		mline_t *shape = character == 0 ? player_arrow : character == 1 ? cheat_player_arrow : thintriangle_guy;
		int count = character == 0 ? 7 : character == 1 ? 16 : 3;
		AM_drawLineCharacter(shape, count, character == 2 ? 16 * FRACUNIT : 0, angles[orientation], 209, positions[position][0], positions[position][1]);
	}
	return 0;
}
