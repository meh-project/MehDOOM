// Oracle: actual pinned P_SpawnMissile and P_CheckMissileSpawn. The allocation
// stub retains P_SpawnMobj's lastlook draw; collision uses a controlled outcome.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MF_SHADOW 0x40000
#define MF_MISSILE 0x10000
typedef int mobjtype_t;
typedef struct { fixed_t speed; int seesound; } mobjinfo_t;
typedef struct mobj_s {
	fixed_t x,y,z,momx,momy,momz; angle_t angle; int flags,tics;
	mobjinfo_t *info; struct mobj_s *target;
} mobj_t;
static mobj_t spawned;
static mobjinfo_t info;
static int blocked;
static fixed_t viewx,viewy;
#include "missile-angle-reference.inc"
static mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
	(void)type; memset(&spawned,0,sizeof(spawned)); spawned.x=x;spawned.y=y;spawned.z=z;spawned.flags=MF_MISSILE;spawned.tics=4;spawned.info=&info;P_Random();return &spawned;
}
static void S_StartSound(mobj_t *mo,int sound) { (void)mo;(void)sound; }
static int P_TryMove(mobj_t *mo,fixed_t x,fixed_t y) { (void)mo;(void)x;(void)y;return !blocked; }
static void P_ExplodeMissile(mobj_t *mo) { mo->momx=mo->momy=mo->momz=0;mo->tics=6-(P_Random()&3);if(mo->tics<1)mo->tics=1;mo->flags&=~MF_MISSILE; }
#include "missile-reference.inc"
int main(void) {
	int speeds[]={10,15,20,25}, positions[][2]={{128,128},{-128,-128},{0,0},{96,64},{-96,-64}}, heights[]={0,80,160}, seeds[]={0,1,17,255};
	for(int s=0;s<4;s++) for(int p=0;p<5;p++) for(int h=0;h<3;h++) for(int shadow=0;shadow<2;shadow++) for(int block=0;block<2;block++) for(int r=0;r<4;r++) {
		info.speed=speeds[s]*FRACUNIT;blocked=block; mobj_t source={0},dest={0}; source.x=-96*FRACUNIT;source.y=-64*FRACUNIT;source.z=16*FRACUNIT;
		dest.x=positions[p][0]*FRACUNIT;dest.y=positions[p][1]*FRACUNIT;dest.z=heights[h]*FRACUNIT;dest.flags=shadow?MF_SHADOW:0;
		M_ClearRandom();for(int i=0;i<seeds[r];i++)P_Random();mobj_t *mo=P_SpawnMissile(&source,&dest,0);
		printf("%d %d %d %d %d %d %d %d %d %d %d %d %u %d %d %d\n",s,p,h,shadow,block,seeds[r],mo->x,mo->y,mo->z,mo->momx,mo->momy,mo->momz,mo->angle,mo->tics,!!(mo->flags&MF_MISSILE),prndindex);
	}
	return 0;
}
