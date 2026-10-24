// Use original sector clipping and gibbing; damage is disabled for these cases.
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define MF_SOLID 2
#define MF_SHOOTABLE 4
#define MF_DROPPED 0x20000
enum { S_GIBS=1, MT_BLOOD, exe_doom_1_2 };
typedef struct { fixed_t x,y,z,floorz,ceilingz,height,radius,momx,momy; int health,flags; } mobj_t;
static fixed_t tmfloorz,tmceilingz;
static int nofit,crushchange,leveltime,gameversion=3;
static boolean P_CheckPosition(mobj_t *thing,fixed_t x,fixed_t y) { (void)thing; (void)x; (void)y; return true; }
static void P_SetMobjState(mobj_t *thing,int state) { (void)thing; (void)state; }
static void P_RemoveMobj(mobj_t *thing) { (void)thing; abort(); }
static void P_DamageMobj(mobj_t *thing,mobj_t *inflictor,mobj_t *source,int damage) { (void)thing; (void)inflictor; (void)source; (void)damage; abort(); }
static mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,int type) { (void)x; (void)y; (void)z; (void)type; abort(); }
static int P_SubRandom(void) { abort(); }
#include "height-reference.inc"
#include "body-sector-reference.inc"

int main(void)
{
	int floors[]={-32,0,32},gaps[]={0,8,14,24,56,128},offsets[]={0,8,-8,64,128};
	for (int body=0;body<5;body++) for (int f=0;f<3;f++) for (int c=0;c<6;c++)
	for (int z=0;z<5;z++) for (int old=0;old<2;old++) {
		mobj_t mo={0}; mo.floorz=old*32*FRACUNIT; mo.ceilingz=mo.floorz+128*FRACUNIT; mo.z=mo.floorz+offsets[z]*FRACUNIT;
		mo.height=(body==0?56:body<3?14:0)*FRACUNIT; mo.radius=(body<3?16:0)*FRACUNIT;
		mo.health=(body==1 || body==3)?0:100; mo.flags=body==0?MF_SHOOTABLE|MF_SOLID:0;
		tmfloorz=floors[f]*FRACUNIT; tmceilingz=tmfloorz+gaps[c]*FRACUNIT; nofit=0; PIT_ChangeSector(&mo);
		printf("%d %d %d %d %d %d %d %d %d %d %d\n",body,floors[f],gaps[c],offsets[z],old*32,mo.z,mo.floorz,mo.ceilingz,mo.height,mo.radius,!nofit);
	}
	return 0;
}
