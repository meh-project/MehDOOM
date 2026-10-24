/* Actual pinned impact functions; allocation preserves the lastlook random draw. */
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "../reference/chocolate-doom/src/doom/info.h"
#include "../reference/chocolate-doom/src/m_fixed.h"
#define MELEERANGE (64*FRACUNIT)
typedef struct mobj_s { fixed_t x,y,z,momz; int tics,state; } mobj_t;
static mobj_t effect;
static fixed_t attackrange;
static int duration(int state) { switch(state) {
#include "impact-tics.inc"
 default: abort();
} }
static mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
 effect=(mobj_t){0};effect.x=x;effect.y=y;effect.z=z;effect.state=type==MT_PUFF?S_PUFF1:S_BLOOD1;effect.tics=duration(effect.state);P_Random();return &effect;
}
static void P_SetMobjState(mobj_t *mo,int state) { mo->state=state;mo->tics=duration(state); }
#include "impact-reference.inc"
int main(void) {
 int damages[]={0,1,8,9,12,13,20,100};int heights[]={0,65536,36*65536,2147483647,(-2147483647-1),103424};
 for(int n=0;n<4096;n++) {
  fixed_t x=(n%7-3)*16*FRACUNIT,y=(n%5-2)*16*FRACUNIT,z=heights[(n/9)%6];
  M_ClearRandom();for(int i=0;i<(n/24)%256;i++)P_Random();attackrange=n%3==1?MELEERANGE:MELEERANGE+1;
  if(n%3==2) P_SpawnBlood(x,y,z,damages[(n/3)%8]); else P_SpawnPuff(x,y,z);
  printf("%d %d %d %d %d %d %d\n",effect.x,effect.y,effect.z,effect.momz,effect.state,effect.tics,prndindex);
 }
}
