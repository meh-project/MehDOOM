// Retain the pinned XY routine and make its collision-free try calls observable.
#define main basic_movement_main
#include "c_movement_reference.c"
#undef main

int main(void)
{
	fixed_t speeds[] = {0, 1, -1, 0x1000-1, -0x1000+1, FRACUNIT/4, -FRACUNIT/4,
		FRACUNIT/4+1, -FRACUNIT/4-1, 7*FRACUNIT, -7*FRACUNIT, 15*FRACUNIT,
		-15*FRACUNIT, 16*FRACUNIT, -16*FRACUNIT, 30*FRACUNIT, -30*FRACUNIT, 40*FRACUNIT, -40*FRACUNIT};
	for (int corpse=0;corpse<2;corpse++) for (int portal=0;portal<2;portal++)
	for (unsigned x=0;x<sizeof(speeds)/sizeof(*speeds);x++) for (unsigned y=0;y<sizeof(speeds)/sizeof(*speeds);y++) {
		mobj_t mo={0}; player_t player={0}; mo.player=&player; player.mo=&mo; mo.state=&states[S_PLAY];
		mo.x=portal?-8*FRACUNIT:0; mo.z=mo.floorz=portal?32*FRACUNIT:0; mo.ceilingz=128*FRACUNIT;
		mo.subsector=&portal_subs[0]; mo.momx=speeds[x]; mo.momy=speeds[y]; mo.flags=corpse?MF_CORPSE:0;
		portal_world=portal; try_count=0; P_XYMovement(&mo);
		printf("%d %d %d %d %d %d %d %d %d\n",corpse,portal,speeds[x],speeds[y],mo.x,mo.y,mo.momx,mo.momy,try_count);
	}
	return 0;
}
