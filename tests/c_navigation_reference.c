/* P_Move/P_TryWalk/P_NewChaseDir from the pinned source, with scripted
 * P_TryMove results. Map geometry and actual door effects are tested in Meh. */
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/doomtype.h"
#include "../reference/chocolate-doom/src/m_fixed.h"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MF_FLOAT 0x4000
#define MF_INFLOAT 0x200000
#define FLOATSPEED (4*FRACUNIT)
typedef enum { DI_EAST,DI_NORTHEAST,DI_NORTH,DI_NORTHWEST,DI_WEST,DI_SOUTHWEST,DI_SOUTH,DI_SOUTHEAST,DI_NODIR } dirtype_t;
static dirtype_t opposite[]={DI_WEST,DI_SOUTHWEST,DI_SOUTH,DI_SOUTHEAST,DI_EAST,DI_NORTHEAST,DI_NORTH,DI_NORTHWEST,DI_NODIR};
static dirtype_t diags[]={DI_NORTHWEST,DI_NORTHEAST,DI_SOUTHWEST,DI_SOUTHEAST};
typedef struct { int speed; } mobjinfo_t;
typedef struct mobj_s { fixed_t x,y,z,floorz;int flags,movedir,movecount;mobjinfo_t *info;struct mobj_s *target; } mobj_t;
typedef struct { int special,flags; } line_t;
static fixed_t xspeed[]={65536,47000,0,-47000,-65536,-47000,0,47000};
static fixed_t yspeed[]={0,47000,65536,47000,0,-47000,-65536,-47000};
static boolean floatok;static int numspechit;static line_t *spechit[3];
static line_t lines[3];static fixed_t tmfloorz;static int mode,tryok,mask;
static void I_Error(const char *message) { fprintf(stderr,"%s\n",message);exit(1); }
static boolean P_UseSpecialLine(mobj_t *actor,line_t *line,int side) { return !(line->flags&32) && (line->special==1 || line->special==32); }
static boolean P_TryMove(mobj_t *actor,fixed_t x,fixed_t y) {
 int ok=mode?!!(mask&(1<<actor->movedir)):tryok;
 if(mode) { floatok=false;numspechit=0;tmfloorz=0; }
 if(ok) { actor->x=x;actor->y=y;actor->floorz=tmfloorz; }
 return ok;
}
#include "navigation-reference.inc"
int main(void) {
 int floors[]={-64,0,32,80},heights[]={-8,0,32,100},offsets[]={-100,-11,-10,-1,0,1,10,11,100};
 for(int n=0;n<4096;n++) {
  mobjinfo_t info={8};mobj_t actor={0},target={0};actor.info=&info;actor.target=&target;actor.movedir=n%9;
  mode=0;tryok=n/9%3==0;floatok=n/11%2;tmfloorz=floors[n/17%4]*FRACUNIT;actor.z=heights[n/19%4]*FRACUNIT;
  actor.floorz=-16*FRACUNIT;actor.flags=(n/13%2?MF_FLOAT:0)|(n/31%2?MF_INFLOAT:0);
  numspechit=n/23%4;int specials[]={1,32,2};for(int i=0;i<3;i++) { lines[i]=(line_t){specials[i],(n/29&(1<<i))?32:0};spechit[i]=&lines[i]; }
  int good=P_Move(&actor);printf("%d %d %d %d %d %d",good,actor.x,actor.y,actor.z,actor.flags,actor.movedir);
  actor=(mobj_t){0};actor.info=&info;actor.target=&target;actor.movedir=n%9;actor.movecount=79;
  target.x=offsets[n/7%9]*FRACUNIT;target.y=offsets[n/13%9]*FRACUNIT;
  mode=1;mask=n/3%256;M_ClearRandom();for(int i=0;i<n/17%256;i++)P_Random();P_NewChaseDir(&actor);
  printf(" %d %d %d %d %d\n",actor.x,actor.y,actor.movedir,actor.movecount,prndindex);
 }
}
