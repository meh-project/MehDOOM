// Exercise the pinned plane, rider clipping and platform routines unchanged.
#include "c_plane_reference.h"
typedef enum { up, down, waiting, in_stasis } plat_e;
typedef enum { perpetualRaise, downWaitUpStay, raiseAndChange, raiseToNearestAndChange, blazeDWUS } plattype_e;
typedef struct {
	sector_t *sector; fixed_t speed,low,high;
	int count,wait; plat_e status; plattype_e type; boolean crush;
} plat_t;
static void P_RemoveActivePlat(plat_t *plat) { (void)plat; removed=1; }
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
