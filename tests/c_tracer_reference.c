// Actual A_Tracer and puff routines with controlled targets and effect allocation.
#include <stdio.h>
#include <stdlib.h>
#include "p_local.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "vile-info.inc"
#include "vile-states.inc"
fixed_t viewx,viewy,attackrange;
int gametic,TRACEANGLE=0xc000000;
static mobj_t effects[2];static int count;
boolean P_SetMobjState(mobj_t *mo,statenum_t state) { (void)mo;(void)state;abort(); }
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
	if(count>=2)abort();mobj_t *mo=&effects[count++];*mo=(mobj_t){0};mo->x=x;mo->y=y;mo->z=z;mo->tics=states[mobjinfo[type].spawnstate].tics;P_Random();return mo;
}
#include "vile-angle.inc"
#include "distance.inc"
#include "puff.inc"
#include "tracer.inc"
int main(void)
{
	for(int n=0;n<4096;n++) {
		mobj_t a={0},target={0};a.info=&mobjinfo[MT_TRACER];a.x=-128*FRACUNIT;a.y=64*FRACUNIT;a.z=(n/19%3)*32*FRACUNIT;a.angle=(angle_t)(n/4%16)*(ANG45/2);a.momx=3*FRACUNIT;a.momy=-2*FRACUNIT;a.momz=(n/13%5-2)*FRACUNIT;
		target.x=a.x+(n/7%9-4)*64*FRACUNIT;target.y=a.y+(n/11%9-4)*64*FRACUNIT;target.z=(n/17%3)*48*FRACUNIT;target.health=n/23%3==0?0:100;a.tracer=n/29%3?&target:NULL;
		count=0;gametic=n%4;M_ClearRandom();prndindex=(n*37+n/7)%256;A_Tracer(&a);
		printf("%d %u %d %d %d %d %d",n,a.angle,a.momx,a.momy,a.momz,prndindex,count);
		for(int i=0;i<2;i++){mobj_t *p=&effects[i];if(i<count)printf(" %d %d %d %d %d",p->x,p->y,p->z,p->momz,p->tics);else printf(" 0 0 0 0 0");}putchar('\n');
	}
	return 0;
}
