// Independent open-room oracle using the actual pinned thrust and XY routines.
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#define MAXMOVE (30*FRACUNIT)
#define STOPSPEED 0x1000
#define FRICTION 0xe800
#define MF_SKULLFLY 1
#define MF_MISSILE 2
#define MF_CORPSE 4
#define CF_NOMOMENTUM 1
enum { S_PLAY, S_PLAY_RUN1 };
typedef struct { int unused; } state_t;
static state_t states[5];
typedef struct { fixed_t floorheight; int ceilingpic; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
typedef struct player_s player_t;
typedef struct { int spawnstate; } moverinfo_t;
typedef struct {
	fixed_t x,y,z,floorz,ceilingz,momx,momy,momz;
	angle_t angle; int flags; player_t *player; state_t *state; subsector_t *subsector; moverinfo_t *info;
} mobj_t;
struct player_s { mobj_t *mo; ticcmd_t cmd; int cheats; };
typedef struct { sector_t *backsector; } line_t;
static line_t *ceilingline;
static int skyflatnum=-1;
static boolean onground;
static void P_SetMobjState(mobj_t *mo,int state) { mo->state=&states[state]; }
static int portal_world, try_count;
static sector_t portal_sectors[2] = {{0}, {32 * FRACUNIT}};
static subsector_t portal_subs[2] = {{&portal_sectors[0]}, {&portal_sectors[1]}};
static boolean P_TryMove(mobj_t *mo,fixed_t x,fixed_t y) {
	try_count++; mo->x=x; mo->y=y;
	if (portal_world) { mo->floorz=x > -16*FRACUNIT ? 32*FRACUNIT : 0; mo->subsector=&portal_subs[x >= 0]; }
	return true;
}
static void P_SlideMove(mobj_t *mo) { (void)mo; abort(); }
static void P_RemoveMobj(mobj_t *mo) { (void)mo; abort(); }
static void P_ExplodeMissile(mobj_t *mo) { (void)mo; abort(); }
#include "player-reference.inc"

int main(int argc,char **argv)
{
	sector_t sector={0}; subsector_t sub={&sector};
	mobj_t mo={0}; player_t player={0};
	mo.player=&player; mo.state=&states[S_PLAY]; mo.subsector=&sub; mo.ceilingz=128*FRACUNIT; player.mo=&mo;
	if(argc>1) {
		for(int n=0;n<4096;n++) {
			mo.angle=(uint32_t)n*0x9e3779b9u;mo.momx=mo.momy=0;mo.z=n%3==0?FRACUNIT:0;
			player.cmd.forwardmove=n%255-127;player.cmd.sidemove=(n*17)%256-128;player.cmd.angleturn=(n*127)%65536-32768;
			angle_t before=mo.angle;P_MovePlayer(&player);
			printf("%d %d %d %d %u %d %d %d %u\n",n,player.cmd.forwardmove,player.cmd.sidemove,player.cmd.angleturn,before,mo.z,mo.momx,mo.momy,mo.angle);
		}
		return 0;
	}
	int turnheld=0;
	for (int tick=0;tick<210;tick++) {
		int forward=0,side=0,turn=0,run=0;
		if (tick<40) forward=1;
		else if (tick<60) {forward=1;run=1;}
		else if (tick<80) side=1;
		else if (tick<100) {turn=1;forward=1;}
		else if (tick<120) {turn=-1;side=-1;}
		else if (tick<150) forward=-1;
		if (turn) turnheld++; else turnheld=0;
		player.cmd.forwardmove=forward*(run?50:25);
		player.cmd.sidemove=side*(run?40:24);
		player.cmd.angleturn=turn*(turnheld<6?320:run?1280:640);
		P_MovePlayer(&player); P_XYMovement(&mo);
		printf("%d %d %d %d %u\n",mo.x,mo.y,mo.momx,mo.momy,mo.angle);
	}
	return 0;
}
