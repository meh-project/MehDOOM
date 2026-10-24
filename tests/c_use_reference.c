/* Actual pinned use-line and BLOCKMAP traversal. The activation/sound sinks
 * record which line and side were dispatched without changing the fixture. */
#include <stdio.h>
#include <stdlib.h>
#include <limits.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#define PT_ADDLINES 1
#define PT_ADDTHINGS 2
#define PT_EARLYOUT 4
#define MAPBLOCKSHIFT 23
#define MAPBLOCKSIZE (128*FRACUNIT)
#define MAPBTOFRAC 7
#define USERANGE (64*FRACUNIT)
#define sfx_noway 1
typedef struct { fixed_t x,y; } vertex_t;
typedef struct { fixed_t floorheight,ceilingheight; } sector_t;
typedef struct { vertex_t *v1,*v2;fixed_t dx,dy;int flags,special,sidenum[2],validcount;sector_t *frontsector,*backsector; } line_t;
typedef struct { fixed_t x,y;angle_t angle; } mobj_t;
typedef struct { mobj_t *mo; } player_t;
typedef struct { fixed_t x,y,dx,dy; } divline_t;
typedef struct { fixed_t frac;boolean isaline;union { line_t *line;mobj_t *thing; } d; } intercept_t;
typedef boolean (*traverser_t)(intercept_t*);
static divline_t trace;static intercept_t intercepts[256],*intercept_p;
static boolean earlyout;static int validcount,bmapwidth=4,bmapheight=4;
static fixed_t bmaporgx=-256*FRACUNIT,bmaporgy=-256*FRACUNIT,openrange,opentop,openbottom,lowfloor;
static short blockmap[16],blockmaplump[176];static line_t lines[9];
static void InterceptsOverrun(int i,intercept_t *in) { }
static boolean PIT_AddThingIntercepts(mobj_t *thing) { return true; }
static boolean P_BlockThingsIterator(int x,int y,boolean (*func)(mobj_t*)) { return true; }
#include "use-path.inc"
static mobj_t *usething;static int attempted,attemptside,noway;
static void S_StartSound(mobj_t *thing,int sound) { noway++; }
static boolean P_UseSpecialLine(mobj_t *thing,line_t *line,int side) { attempted=(int)(line-lines);attemptside=side;return false; }
#include "use-traverse.inc"
int main(void) {
 vertex_t vertices[8];sector_t sectors[2];int points[][2]={{-256,-256},{-256,256},{0,256},{256,256},{256,-256},{0,-256},{-64,-64},{64,64}};
 for(int i=0;i<8;i++)vertices[i]=(vertex_t){points[i][0]*FRACUNIT,points[i][1]*FRACUNIT};
 for(int i=0;i<9;i++) {
  int a=i<6?i:i==8?6:5,b=i<6?(i+1)%6:i==8?7:2;
  lines[i].v1=&vertices[a];lines[i].v2=&vertices[b];lines[i].dx=vertices[b].x-vertices[a].x;lines[i].dy=vertices[b].y-vertices[a].y;
  lines[i].frontsector=&sectors[i>=2&&i<=4?1:0];lines[i].sidenum[1]=-1;
  if(i>=6) { lines[i].frontsector=&sectors[1];lines[i].backsector=&sectors[0];lines[i].sidenum[1]=1; }
 }
 int origins[]={-240,-192,-128,-64,-1,0,1,64,128,192,240},specials[]={0,1,11,26};
 for(int n=0;n<8192;n++) {
  sectors[0]=(sector_t){0,128*FRACUNIT};sectors[1]=(sector_t){(n/7%4)*32*FRACUNIT,(n/11%5)*32*FRACUNIT};
  for(int i=0;i<9;i++) { lines[i].special=specials[(n/17+i)%4];lines[i].flags=i>=6 && (n/13+i)%4?4:0; }
  for(int cell=0;cell<16;cell++) { int at=cell*11,count=5+(n/31+cell)%5;blockmap[cell]=at;blockmaplump[at]=0;for(int i=0;i<count;i++)blockmaplump[at+1+i]=(i+n/19+cell)%9;blockmaplump[at+count+1]=-1; }
  mobj_t hero={origins[n/23%11]*FRACUNIT,origins[n/29%11]*FRACUNIT,(angle_t)(n%64)*(ANG90/16)};player_t player={&hero};
  attempted=attemptside=-1;noway=0;P_UseLines(&player);printf("%d %d %d\n",attempted,attemptside,noway);
 }
}
