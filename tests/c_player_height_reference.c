// Execute the pinned camera, death-view and Z routines with no XY movement,
// no attacker and no weapon actions. Unexpected non-player services abort.
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#define VIEWHEIGHT (41*FRACUNIT)
#define MAXBOB 0x100000
#define GRAVITY FRACUNIT
#define FLOATSPEED (4*FRACUNIT)
#define MF_FLOAT 0x4000
#define MF_SKULLFLY 0x1000000
#define MF_INFLOAT 0x200000
#define MF_NOGRAVITY 512
#define MF_MISSILE 0x10000
#define MF_NOCLIP 0x1000
#define CF_NOMOMENTUM 4
#define exe_ultimate 1
#define sfx_oof 0
#define ANG5 (ANG90/18)
#define BT_USE 2
enum { PST_LIVE, PST_DEAD, PST_REBORN };
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *mo,*attacker; fixed_t bob,viewheight,deltaviewheight,viewz; int cheats,playerstate,damagecount; struct { int buttons; } cmd; } player_t;
struct mobj_s { fixed_t x,y,z,momx,momy,momz,height,floorz,ceilingz; angle_t angle; int flags; player_t *player; mobj_t *target; };
static boolean onground;
static int leveltime,gameversion=exe_ultimate,sounds;
static void S_StartSound(mobj_t *mo,int sound) { if (!mo->player || sound!=sfx_oof) abort(); sounds++; }
static void P_ExplodeMissile(mobj_t *mo) { (void)mo; abort(); }
static fixed_t P_AproxDistance(fixed_t x,fixed_t y) { (void)x; (void)y; abort(); }
static void P_MovePsprites(player_t *player) { (void)player; }
static angle_t R_PointToAngle2(fixed_t x,fixed_t y,fixed_t a,fixed_t b) { (void)x; (void)y; (void)a; (void)b; abort(); }
#include "player-height.inc"
#include "player-z.inc"
int main(void)
{
	fixed_t momenta[]={-30*FRACUNIT,0,4*FRACUNIT,190*FRACUNIT,256*FRACUNIT};
	fixed_t falls[]={-8*FRACUNIT-1,-8*FRACUNIT,-8*FRACUNIT+1,-16*FRACUNIT,0,4*FRACUNIT};
	for(int dead=0;dead<2;dead++)for(int scenario=0;scenario<120;scenario++) {
		mobj_t mo={0}; player_t p={0}; p.mo=&mo; mo.player=&p; p.playerstate=dead?PST_DEAD:PST_LIVE;
		mo.floorz=((scenario/6)%3-1)*8*FRACUNIT; mo.z=mo.floorz+((scenario/3)%5-1)*16*FRACUNIT;
		mo.ceilingz=mo.floorz+((scenario/5)%4+1)*32*FRACUNIT; mo.height=(dead?14:56)*FRACUNIT;
		mo.momz=falls[scenario%6]; mo.momx=momenta[scenario%5]; mo.momy=momenta[(scenario/5)%5];
		p.viewheight=((scenario/10)%6*8+1)*FRACUNIT; p.deltaviewheight=((scenario%7)-3)*FRACUNIT/4;
		for(int tick=0;tick<16;tick++) {
			leveltime=scenario*7+tick; sounds=0;
			printf("%d %d %d %d %d %d %d %d %d %d %d %d ",dead,leveltime,mo.z,mo.momz,mo.floorz,mo.ceilingz,mo.height,mo.momx,mo.momy,p.viewheight,p.deltaviewheight,p.damagecount);
			onground=mo.z<=mo.floorz;
			if(dead)P_DeathThink(&p);else P_CalcHeight(&p);
			if(mo.z!=mo.floorz || mo.momz)P_ZMovement(&mo);
			printf("%d %d %d %d %d %d %d %d\n",mo.z,mo.momz,p.viewheight,p.deltaviewheight,p.viewz,p.damagecount,sounds,p.bob);
		}
	}
	return 0;
}
