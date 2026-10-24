// Exercise the pinned T_MoveCeiling against the same rider as the platform oracle.
#include "c_plane_reference.h"
#define CEILSPEED FRACUNIT
typedef enum { lowerToFloor, raiseToHighest, lowerAndCrush, crushAndRaise, fastCrushAndRaise, silentCrushAndRaise } ceiling_e;
typedef struct {
	sector_t *sector;
	ceiling_e type;
	fixed_t bottomheight,topheight,speed;
	boolean crush;
	int direction;
} ceiling_t;
static void P_RemoveActiveCeiling(ceiling_t *ceiling) { (void)ceiling; removed=1; }
#include "ceiling-reference.inc"
int main(void) {
	for (int kind=0;kind<6;kind++) {
		world=(sector_t){0,128*FRACUNIT,0}; rider=(mobj_t){0,0,0,0,128*FRACUNIT,56*FRACUNIT}; removed=0;
		ceiling_t ceiling={&world,(ceiling_e)kind,kind==0?0:8*FRACUNIT,128*FRACUNIT,kind==4?2*FRACUNIT:FRACUNIT,kind>=3,-1};
		if (kind==1) { ceiling.direction=1; ceiling.topheight=256*FRACUNIT; }
		for (leveltime=0;leveltime<800;leveltime++) {
			if (!removed) T_MoveCeiling(&ceiling);
			printf("%d %d %d %d %d %d %d %d\n",kind,leveltime,world.ceilingheight,rider.z,rider.ceilingz,ceiling.direction,ceiling.speed,removed);
		}
	}
	return 0;
}
