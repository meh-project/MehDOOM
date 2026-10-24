/* Actual P_TryMove, with prechecked contact lists and fixed open heights.
 * The crossing sink can relocate the mover, clear a pending line special, or
 * clear/replace the shared contact queue as a nested collision check does. */
#include <stdio.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define MF_DROPOFF 0x400
#define MF_NOCLIP 0x1000
#define MF_FLOAT 0x4000
#define MF_TELEPORT 0x8000
typedef struct { fixed_t x,y; } vertex_t;
typedef struct { vertex_t *v1;fixed_t dx,dy;int special; } line_t;
typedef struct { fixed_t x,y,z,height,floorz,ceilingz;int flags; } mobj_t;
static line_t lines[8],*spechit[8];static int numspechit,sample,count,codes[16],changed;
static boolean floatok;static fixed_t tmfloorz,tmceilingz,tmdropoffz;
static int offsets[]={-96,-32,-1,0,1,32,96};
#include "crossing-side.inc"
static boolean P_CheckPosition(mobj_t *thing,fixed_t x,fixed_t y) {
 tmfloorz=tmdropoffz=0;tmceilingz=128*FRACUNIT;numspechit=sample%9;
 for(int i=0;i<numspechit;i++)spechit[i]=&lines[(i*3+sample/19)%8];return true;
}
static void P_UnsetThingPosition(mobj_t *thing) { }
static void P_SetThingPosition(mobj_t *thing) { }
static void P_CrossSpecialLine(int index,int side,mobj_t *thing) {
 codes[count++]=index*2+side;
 if(index==sample/17%8) { thing->x=offsets[sample/23%7]*FRACUNIT;thing->y=offsets[sample/29%7]*FRACUNIT; }
 if(index==sample/31%8)lines[(index+3)%8].special=0;
 if(!changed && index==sample/37%8) { changed=1;numspechit=sample/41%2?2:0;spechit[0]=&lines[(index+1)%8];spechit[1]=&lines[(index+5)%8]; }
}
#include "crossing-reference.inc"
int main(void) {
 int points[][4]={{0,-128,0,128},{-128,0,128,0},{-128,-128,128,128},{-128,128,128,-128},{32,128,32,-128},{128,-32,-128,-32},{-128,-64,128,64},{-64,-128,64,128}};
 vertex_t vertices[8];for(int i=0;i<8;i++){vertices[i]=(vertex_t){points[i][0]*FRACUNIT,points[i][1]*FRACUNIT};lines[i]=(line_t){&vertices[i],(points[i][2]-points[i][0])*FRACUNIT,(points[i][3]-points[i][1])*FRACUNIT,1};}
 int flags[]={0,MF_FLOAT,MF_NOCLIP,MF_TELEPORT};
 for(sample=0;sample<8192;sample++) {
  for(int i=0;i<8;i++)lines[i].special=(sample/11+i)%4!=0;for(int i=0;i<16;i++)codes[i]=-1;count=changed=0;
  mobj_t thing={offsets[sample%7]*FRACUNIT,offsets[sample/3%7]*FRACUNIT,0,16*FRACUNIT,0,128*FRACUNIT,flags[sample/13%4]};
  P_TryMove(&thing,offsets[sample/7%7]*FRACUNIT,offsets[sample/5%7]*FRACUNIT);
  printf("%d",count);for(int i=0;i<16;i++)printf(" %d",codes[i]);printf(" %d %d\n",thing.x,thing.y);
 }
}
