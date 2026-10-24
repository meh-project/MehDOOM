/* Actual pinned intersection and traversal routines. All geometry is supplied
 * directly so this oracle isolates ray arithmetic from BLOCKMAP enumeration. */
#include <stdio.h>
#include <limits.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define ML_TWOSIDED 4
#define MF_SHOOTABLE 4
#define MF_NOBLOOD 0x80000
#define PT_ADDLINES 1
#define PT_ADDTHINGS 2
#define MT_EXTRABFG 1
#define PT_EARLYOUT 4
#define MAPBLOCKSHIFT 23
#define MAPBLOCKSIZE (128*FRACUNIT)
#define MAPBTOFRAC 7
#define MF_NOSECTOR 8
#define MF_NOBLOCKMAP 16
#define LINKED_LIST_CHECK_NO_CYCLE(...) ((void)0)
typedef struct { fixed_t x,y; } vertex_t;
typedef struct mobj_s mobj_t;
typedef struct { fixed_t floorheight,ceilingheight; int ceilingpic; mobj_t *thinglist; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
typedef struct { vertex_t *v1,*v2; fixed_t dx,dy; int flags,special,sidenum[2],validcount; sector_t *frontsector,*backsector; } line_t;
struct mobj_s { fixed_t x,y,z,height,radius; int flags,id; angle_t angle; mobj_t *target,*snext,*sprev,*bnext,*bprev; subsector_t *subsector; };
typedef struct { fixed_t x,y,dx,dy; } divline_t;
typedef struct { fixed_t frac; boolean isaline; union { line_t *line; mobj_t *thing; } d; } intercept_t;
typedef boolean (*traverser_t)(intercept_t*);
static divline_t trace;
static intercept_t intercepts[256],*intercept_p,*stopped;
static boolean earlyout;
static fixed_t openrange,opentop,openbottom,lowfloor,topslope,bottomslope;
static fixed_t shootz,attackrange,aimslope;
static mobj_t *linetarget,*shootthing;
static int la_damage,skyflatnum=-1;
static vertex_t vertices[6];static sector_t sectors[2];static line_t lines[7];static mobj_t things[3];
static int useblocks,validcount,bmapwidth=4,bmapheight=4;
static fixed_t bmaporgx=-256*FRACUNIT,bmaporgy=-256*FRACUNIT;
static short blockmap[16],blockmaplump[144];static mobj_t *blocklinks[16];
static subsector_t dummy;
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y) { dummy.sector=&sectors[0];return &dummy; }
static void InterceptsOverrun(int i,intercept_t *in) { (void)i;(void)in; }
#include "shot-path.inc"
#define P_PathTraverse Original_PathTraverse
#include "shot-blocks.inc"
#undef P_PathTraverse
static boolean P_PathTraverse(fixed_t x1,fixed_t y1,fixed_t x2,fixed_t y2,int flags,traverser_t func);
static mobj_t *P_SubstNullMobj(mobj_t *mo) { return mo; }
static void P_ShootSpecialLine(mobj_t *mo,line_t *line) { (void)mo;(void)line; }
static fixed_t impactx,impacty,impactz;
static void P_SpawnPuff(fixed_t x,fixed_t y,fixed_t z) { impactx=x;impacty=y;impactz=z; }
static void P_SpawnBlood(fixed_t x,fixed_t y,fixed_t z,int damage) { P_SpawnPuff(x,y,z); }
static int bfgmode,bfgdamage[3],bfgcount;
static uint32_t bfgeffects;
// BFG targets stay alive with zero pain chance. Retain their one pain draw so
// the actual spray routine's allocation/damage random ordering is observable.
static void P_DamageMobj(mobj_t *mo,mobj_t *source,mobj_t *inflictor,int damage) { if(bfgmode){bfgdamage[mo->id]+=damage;P_Random();} }
static mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,int type) {
 static mobj_t effect;P_Random();bfgcount++;
 bfgeffects=(bfgeffects^(uint32_t)x)*16777619u;bfgeffects=(bfgeffects^(uint32_t)y)*16777619u;bfgeffects=(bfgeffects^(uint32_t)z)*16777619u;return &effect;
}
#include "shot-traverse.inc"
static fixed_t bulletslope;
#include "bullet-reference.inc"
static traverser_t native;
static boolean visit(intercept_t *in) { boolean keep=native(in);if(!keep)stopped=in;return keep; }
static boolean P_PathTraverse(fixed_t x1,fixed_t y1,fixed_t x2,fixed_t y2,int flags,traverser_t func) {
 native=func;stopped=NULL;
 if(useblocks)return Original_PathTraverse(x1,y1,x2,y2,flags,visit);
 if((x1&(128*FRACUNIT-1))==0)x1+=FRACUNIT;
 if((y1&(128*FRACUNIT-1))==0)y1+=FRACUNIT;
 trace=(divline_t){x1,y1,x2-x1,y2-y1};intercept_p=intercepts;stopped=NULL;earlyout=false;
 for(int i=0;i<7;i++)PIT_AddLineIntercepts(&lines[i]);
 for(int i=0;i<3;i++)PIT_AddThingIntercepts(&things[i]);
 native=func;return P_TraverseIntercepts(visit,FRACUNIT);
}
int main(int argc,char **argv) {
 useblocks=argc>1?atoi(argv[1]):0;
 for(int cell=0;cell<16;cell++) { blockmap[cell]=cell*9;blockmaplump[cell*9]=0;for(int i=0;i<7;i++)blockmaplump[cell*9+1+i]=i;blockmaplump[cell*9+8]=-1; }
 int points[][2]={{-256,-256},{-256,256},{0,256},{256,256},{256,-256},{0,-256}};
 for(int i=0;i<6;i++)vertices[i]=(vertex_t){points[i][0]*FRACUNIT,points[i][1]*FRACUNIT};
 for(int i=0;i<7;i++) {
  int a=i==6?5:i,b=i==6?2:(i+1)%6;
  lines[i].v1=&vertices[a];lines[i].v2=&vertices[b];lines[i].dx=vertices[b].x-vertices[a].x;lines[i].dy=vertices[b].y-vertices[a].y;
  lines[i].frontsector=&sectors[i>=2&&i<=4?1:0];lines[i].sidenum[1]=-1;
 }
 lines[6].frontsector=&sectors[1];lines[6].backsector=&sectors[0];lines[6].sidenum[1]=1;
 int ranges[]={64*FRACUNIT+1,64*FRACUNIT,128*FRACUNIT,256*FRACUNIT,2048*FRACUNIT},origins[]={-192,-128,-1,0,64};
 for(int n=0;n<10240;n++) {
  bfgmode=0;
  sectors[0]=(sector_t){0,128*FRACUNIT,0};sectors[1]=(sector_t){(n/5%4)*32*FRACUNIT,(n/7%5+1)*32*FRACUNIT,0};
  lines[6].flags=n/11%4==0?0:ML_TWOSIDED;
  things[0]=(mobj_t){origins[n/13%5]*FRACUNIT,(n/17%5-2)*16*FRACUNIT,(n%3)*24*FRACUNIT,56*FRACUNIT,16*FRACUNIT,MF_SHOOTABLE,-1};
  things[1]=(mobj_t){(64+n%4*32)*FRACUNIT,(n%5-2)*12*FRACUNIT,(n/19%3)*32*FRACUNIT,(n/23%3+1)*16*FRACUNIT,20*FRACUNIT,MF_SHOOTABLE,1};
  things[2]=(mobj_t){(-64+n%3*64)*FRACUNIT,32*FRACUNIT,32*FRACUNIT,56*FRACUNIT,32*FRACUNIT,n/29%2?MF_SHOOTABLE:0,2};
  if(n>=8192){sectors[1].floorheight=-128*FRACUNIT;things[1].height=56*FRACUNIT;things[1].z=-14*FRACUNIT;}
  memset(blocklinks,0,sizeof(blocklinks));for(int i=0;i<3;i++){things[i].flags|=MF_NOSECTOR;P_SetThingPosition(&things[i]);}
  angle_t angle=(angle_t)(n%16)*(ANG90/4);fixed_t range=ranges[n/31%5],slope=(n/3%9-4)*FRACUNIT/8;
  int actor=0,wall=0,line=-1;fixed_t fraction=FRACUNIT;
  if(n%2) {
   slope=P_AimLineAttack(&things[0],angle,range);
   if(linetarget) { actor=linetarget->id;fraction=stopped->frac; }
   impactx=trace.x+FixedMul(trace.dx,fraction);impacty=trace.y+FixedMul(trace.dy,fraction);impactz=shootz+FixedMul(slope,FixedMul(fraction,range));
  } else {
   P_LineAttack(&things[0],angle,range,slope,5);
   if(stopped) { fraction=stopped->frac;if(stopped->isaline){wall=1;line=stopped->d.line-lines;}else actor=stopped->d.thing->id; }
   else {impactx=trace.x+trace.dx;impacty=trace.y+trace.dy;impactz=shootz+FixedMul(slope,range);}
  }
  printf("%d %d %d %d %d %d %d %d",actor,wall,line,FixedMul(range,fraction),slope,impactx,impacty,impactz);
  things[0].angle=angle;P_BulletSlope(&things[0]);printf(" %d %d",bulletslope,linetarget?linetarget->id:0);
  bfgmode=1;bfgdamage[1]=bfgdamage[2]=bfgcount=0;bfgeffects=2166136261u;M_ClearRandom();for(int i=0;i<n%256;i++)P_Random();
  mobj_t ball={0};ball.angle=angle;ball.target=&things[0];A_BFGSpray(&ball);
  printf(" %d %d %d %d %u\n",bfgdamage[1],bfgdamage[2],bfgcount,prndindex,bfgeffects);
 }
}
