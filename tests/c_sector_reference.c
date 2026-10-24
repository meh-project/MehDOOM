/* P_ChangeSector and the original live block iterator. The callback records
 * visits and performs a controlled removal or re-link instead of damage. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define MF_NOSECTOR 8
#define MF_NOBLOCKMAP 16
#define MAPBLOCKSHIFT 23
#define LINKED_LIST_CHECK_NO_CYCLE(...) ((void)0)
enum {BOXTOP,BOXBOTTOM,BOXLEFT,BOXRIGHT};
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *thinglist;int blockbox[4]; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
struct mobj_s { fixed_t x,y;int flags,id;mobj_t *snext,*sprev,*bnext,*bprev;subsector_t *subsector; };
static fixed_t bmaporgx=-512*FRACUNIT,bmaporgy=-512*FRACUNIT;
static int bmapwidth=8,bmapheight=8;static mobj_t *blocklinks[64],objects[9];
static sector_t sector;static subsector_t sub={&sector};static boolean nofit,crushchange;
static int count,events[128],mutation,selected,moved;
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y) { return &sub; }
#include "sector-blocks.inc"
static boolean PIT_ChangeSector(mobj_t *target) {
 if(count>=128)abort();events[count++]=target->id;
 if(!moved && mutation && target==&objects[selected]) {
  moved=1;mobj_t *next=target->bnext;P_UnsetThingPosition(target);
  if(mutation==4){if(next){P_UnsetThingPosition(next);P_SetThingPosition(next);}return true;}
  if(mutation==2)target->x+=128*FRACUNIT;if(mutation==3)target->y+=128*FRACUNIT;
  if(mutation!=1)P_SetThingPosition(target);
 }
 return true;
}
#include "sector-reference.inc"
int main(void) {
 for(int n=0;n<8192;n++) {
  memset(blocklinks,0,sizeof(blocklinks));memset(objects,0,sizeof(objects));count=moved=0;mutation=n/13%5;selected=n/17%9;
  for(int i=0;i<9;i++){mobj_t *o=&objects[i];o->id=i?i:-1;o->x=((n+i*3)%17-8)*64*FRACUNIT;o->y=((n/3+i*5)%17-8)*64*FRACUNIT;o->flags=MF_NOSECTOR|((n+i)%7==0?MF_NOBLOCKMAP:0);P_SetThingPosition(o);}
  int left=n%9-1,bottom=n/7%9-1;sector.blockbox[BOXLEFT]=left;sector.blockbox[BOXRIGHT]=left+1+n/5%5;sector.blockbox[BOXBOTTOM]=bottom;sector.blockbox[BOXTOP]=bottom+1+n/11%5;
  P_ChangeSector(&sector,n&1);printf("%d",count);for(int i=0;i<count;i++)printf(" %d",events[i]);printf(" %d\n",moved);
 }
}
