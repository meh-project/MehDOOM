// Exercise the pinned plane, rider clipping and platform routines unchanged.
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#define FRACUNIT 65536
#define false 0
#define true 1
typedef int boolean;
typedef int32_t fixed_t;
typedef enum { ok, crushed, pastdest } result_e;
typedef enum { up, down, waiting, in_stasis } plat_e;
typedef enum { perpetualRaise, downWaitUpStay, raiseAndChange, raiseToNearestAndChange, blazeDWUS } plattype_e;
typedef struct { fixed_t floorheight, ceilingheight; int soundorg; } sector_t;
typedef struct { fixed_t x,y,z,floorz,ceilingz,height; } mobj_t;
typedef struct {
	sector_t *sector; fixed_t speed,low,high;
	int count,wait; plat_e status; plattype_e type; boolean crush;
} plat_t;
static sector_t world;
static mobj_t rider;
static fixed_t tmfloorz,tmceilingz;
static int leveltime, removed;
enum { sfx_stnmov, sfx_pstart, sfx_pstop };
static void S_StartSound(void *origin,int sound) { (void)origin; (void)sound; }
static void P_RemoveActivePlat(plat_t *plat) { (void)plat; removed=1; }
static boolean P_CheckPosition(mobj_t *thing,fixed_t x,fixed_t y) {
	(void)thing; (void)x; (void)y; tmfloorz=world.floorheight; tmceilingz=world.ceilingheight; return true;
}
#include "height-reference.inc"
static boolean P_ChangeSector(sector_t *sector,boolean crush) {
	(void)sector; (void)crush; return !P_ThingHeightClip(&rider);
}
#include "plane-reference.inc"
#include "platform-reference.inc"

int main(void)
{
	for (int scenario=0;scenario<5;scenario++) {
		world=(sector_t){64*FRACUNIT,192*FRACUNIT,0};
		rider=(mobj_t){0,0,64*FRACUNIT,64*FRACUNIT,192*FRACUNIT,56*FRACUNIT};
		plat_t platform={&world,4*FRACUNIT,0,64*FRACUNIT,0,105,down,downWaitUpStay,false};
		if (scenario==1) { platform.speed=8*FRACUNIT; platform.type=blazeDWUS; }
		if (scenario==2) { world.ceilingheight=80*FRACUNIT; rider.ceilingz=world.ceilingheight; world.floorheight=0; rider.z=0; rider.floorz=0; platform.status=up; }
		if (scenario==3) { platform.speed=FRACUNIT; platform.type=perpetualRaise; }
		if (scenario==4) { platform.speed=FRACUNIT/2; platform.high=88*FRACUNIT; platform.status=up; platform.type=raiseAndChange; platform.wait=0; }
		removed=0;
		for (leveltime=0;leveltime<400;leveltime++) {
			if (!removed) T_PlatRaise(&platform);
			printf("%d %d %d %d %d %d %d %d %d\n",scenario,leveltime,world.floorheight,rider.z,rider.floorz,rider.ceilingz,platform.status,platform.count,removed);
		}
	}
	return 0;
}
