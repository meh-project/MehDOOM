/* Actual pinned cell walker and block-list link/unlink routines. Sector links
 * are disabled so block order can be compared independently. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#define MF_NOSECTOR 8
#define MF_NOBLOCKMAP 16
#define MAPBLOCKSHIFT 23
#define MAPBLOCKSIZE (128*FRACUNIT)
#define MAPBTOFRAC 7
#define PT_EARLYOUT 4
#define PT_ADDLINES 1
#define PT_ADDTHINGS 2
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *thinglist; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
struct mobj_s { fixed_t x,y; int flags,id; mobj_t *snext,*sprev,*bnext,*bprev; subsector_t *subsector; };
typedef struct { fixed_t x,y,dx,dy; } divline_t;
typedef struct { int unused; } intercept_t;
static fixed_t bmaporgx,bmaporgy;
static int bmapwidth=4,bmapheight=4,validcount,earlyout;
static mobj_t *blocklinks[16];
static divline_t trace;
static intercept_t intercepts[1],*intercept_p;
static int visited[64][2],visitcount;
static sector_t sector;static subsector_t sub={&sector};
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y) { return &sub; }
static boolean PIT_AddLineIntercepts(void *line) { return true; }
static boolean PIT_AddThingIntercepts(mobj_t *thing) { return true; }
static boolean P_BlockLinesIterator(int x,int y,boolean(*func)(void*)) { visited[visitcount][0]=x;visited[visitcount++][1]=y;return true; }
static boolean P_BlockThingsIterator(int x,int y,boolean(*func)(mobj_t*)) { return true; }
static boolean P_TraverseIntercepts(boolean(*func)(intercept_t*),fixed_t maxfrac) { return true; }
#include "block-reference.inc"
int main(void) {
 int ranges[]={1,8,16,64,128,2048,10000};
 for(int n=0;n<4096;n++) {
  memset(blocklinks,0,sizeof(blocklinks));mobj_t objects[8]={0};bmaporgx=(n%3-1)*128*FRACUNIT;bmaporgy=(n/3%3-1)*128*FRACUNIT;
  for(int i=0;i<8;i++) {
   objects[i].id=i?i:-1;objects[i].flags=MF_NOSECTOR|((n+i)%7==0?MF_NOBLOCKMAP:0);
   objects[i].x=((n+i*3)%11*64-320)*FRACUNIT;objects[i].y=((n+i*5)%11*64-320)*FRACUNIT;P_SetThingPosition(&objects[i]);
  }
  for(int step=0;step<4;step++) {
   mobj_t *obj=&objects[(n+step*3)%8];P_UnsetThingPosition(obj);
   if(step==1)obj->x+=64*FRACUNIT;
   if(step==2){obj->x-=128*FRACUNIT;obj->y+=128*FRACUNIT;obj->flags^=MF_NOBLOCKMAP;}
   if(step==3)obj->y-=64*FRACUNIT;
   P_SetThingPosition(obj);
  }
  fixed_t x=(n/11%17-8)*64*FRACUNIT,y=(n/13%17-8)*64*FRACUNIT;
  if(n%4==1)x+=FRACUNIT/2;
  if(n%4==2)y+=FRACUNIT/2;
  angle_t angle=(angle_t)(n%32)*(ANG90/8);int range=ranges[n/17%7];visitcount=0;
  P_PathTraverse(x,y,x+range*finecosine[angle>>ANGLETOFINESHIFT],y+range*finesine[angle>>ANGLETOFINESHIFT],PT_ADDLINES,NULL);
  printf("%d",visitcount);for(int i=0;i<visitcount;i++)printf(" %d %d",visited[i][0],visited[i][1]);
  for(int cell=0;cell<16;cell++) { int count=0;for(mobj_t *obj=blocklinks[cell];obj;obj=obj->bnext)count++;printf(" %d",count);for(mobj_t *obj=blocklinks[cell];obj;obj=obj->bnext)printf(" %d",obj->id); }
  for(int i=0;i<8;i++)printf(" %d",objects[i].bnext?objects[i].bnext->id:0);
  puts("");
 }
}
