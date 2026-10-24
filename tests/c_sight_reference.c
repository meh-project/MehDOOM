/* Actual pinned BSP sight, including the historical horizontal side-test quirk. */
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define ML_TWOSIDED 4
#define NF_SUBSECTOR 32768
#define PT_EARLYOUT 4
#define PT_ADDLINES 1
#define exe_doom_1_2 0
static int gameversion=1;
typedef struct { fixed_t x,y; } vertex_t;
typedef struct { fixed_t floorheight,ceilingheight; } sector_t;
typedef struct { vertex_t *v1,*v2;int flags,validcount;sector_t *frontsector,*backsector; } line_t;
typedef struct { line_t *linedef;sector_t *frontsector,*backsector; } seg_t;
typedef struct { int firstline,numlines;sector_t *sector; } subsector_t;
typedef struct { fixed_t x,y,dx,dy;int children[2]; } node_t;
typedef struct { fixed_t x,y,dx,dy; } divline_t;
typedef struct { fixed_t x,y,z,height;subsector_t *subsector; } mobj_t;
typedef struct { int unused; } intercept_t;
static sector_t sectors[3];static line_t lines[10];static vertex_t vertices[8];static seg_t segs[12];static subsector_t subsectors[3];static node_t nodes[2];
static int numsectors,numnodes,validcount,sightcounts[2];static unsigned char rejectmatrix[2];
static fixed_t sightzstart,topslope,bottomslope,t2x,t2y;static divline_t strace;
static boolean PTR_SightTraverse(intercept_t *in) { abort(); }
static boolean P_PathTraverse(fixed_t x,fixed_t y,fixed_t tx,fixed_t ty,int flags,boolean(*func)(intercept_t*)) { abort(); }
#include "sight-reference.inc"
int main(int argc,char **argv) {
 int layout=atoi(argv[1]),portal=layout!=0,corridor=layout==2,linecount=portal?7:4;numsectors=portal?2:1;numnodes=portal?1:0;
 int room[][2]={{-256,-256},{-256,256},{256,256},{256,-256}};
 int split[][2]={{-256,-256},{-256,256},{0,256},{256,256},{256,-256},{0,-256}};
 for(int i=0;i<(portal?6:4);i++) { vertices[i].x=(portal?split[i][0]:room[i][0])*FRACUNIT;vertices[i].y=(portal?split[i][1]:room[i][1])*FRACUNIT; }
 for(int i=0;i<linecount;i++) {
  lines[i].v1=&vertices[i==6?5:i];lines[i].v2=&vertices[i==6?2:(i+1)%(portal?6:4)];
  lines[i].frontsector=&sectors[portal&&i>=2&&i<=4?1:0];
 }
 if(portal) {
  lines[6].frontsector=&sectors[1];lines[6].backsector=&sectors[0];
  int order[]={0,1,5,6,2,3,4,6};
  for(int i=0;i<8;i++){line_t *line=&lines[order[i]];segs[i]=(seg_t){line,line->frontsector,line->backsector};if(i==3){segs[i].frontsector=&sectors[0];segs[i].backsector=&sectors[1];}}
  subsectors[0]=(subsector_t){0,4,&sectors[0]};subsectors[1]=(subsector_t){4,4,&sectors[1]};nodes[0]=(node_t){0,0,0,512*FRACUNIT,{NF_SUBSECTOR|1,NF_SUBSECTOR}};
 } else {
  for(int i=0;i<4;i++)segs[i]=(seg_t){&lines[i],&sectors[0],NULL};subsectors[0]=(subsector_t){0,4,&sectors[0]};
 }
 if(corridor) {
  int points[][2]={{-256,-256},{-256,256},{0,256},{128,256},{256,256},{256,-256},{128,-256},{0,-256}};
  for(int i=0;i<8;i++)vertices[i]=(vertex_t){points[i][0]*FRACUNIT,points[i][1]*FRACUNIT};
  linecount=10;numsectors=3;numnodes=2;
  for(int i=0;i<10;i++) {
   int a=i==8?7:i==9?6:i,b=i==8?2:i==9?3:(i+1)%8,sector=i==2||i==6?1:i>=3&&i<=5?2:0;
   lines[i]=(line_t){&vertices[a],&vertices[b],0,0,&sectors[sector],NULL};
  }
  lines[8].frontsector=&sectors[1];lines[8].backsector=&sectors[0];lines[9].frontsector=&sectors[2];lines[9].backsector=&sectors[1];
  int order[]={0,1,7,8,2,6,8,9,3,4,5,9};
  for(int i=0;i<12;i++){line_t *line=&lines[order[i]];segs[i]=(seg_t){line,line->frontsector,line->backsector};if(i==3||i==7){sector_t *temp=segs[i].frontsector;segs[i].frontsector=segs[i].backsector;segs[i].backsector=temp;}}
  for(int i=0;i<3;i++)subsectors[i]=(subsector_t){i*4,4,&sectors[i]};
  nodes[1]=(node_t){128*FRACUNIT,0,0,512*FRACUNIT,{NF_SUBSECTOR|2,0}};
 }
 int dx[]={0,0,64,-64,32,-32},dy[]={64,-64,0,0,16,16};
 for(int n=0;n<8192;n++) {
  sectors[0]=(sector_t){0,128*FRACUNIT};sectors[1]=(sector_t){n/7%5*32*FRACUNIT,n/11%5*32*FRACUNIT};lines[corridor?8:6].flags=n/29%4?ML_TWOSIDED:0;rejectmatrix[0]=n/31%(corridor?256:16);
  if(corridor){sectors[2]=(sector_t){n/37%5*24*FRACUNIT,n/41%5*32*FRACUNIT};lines[9].flags=n/43%4?ML_TWOSIDED:0;rejectmatrix[1]=n/47%2;}
  mobj_t first={(n%9-4)*48*FRACUNIT,(n/9%9-4)*48*FRACUNIT,(n/13%7-2)*32*FRACUNIT,(n/17%4+1)*16*FRACUNIT,NULL};
  mobj_t second={(n*7%9-4)*48*FRACUNIT,(n/5*11%9-4)*48*FRACUNIT,(n/19%7-2)*32*FRACUNIT,n/23%5*16*FRACUNIT,NULL};
  if(n%4==1)first.x+=FRACUNIT/2;if(n%4==2)second.y+=FRACUNIT/2;
  first.subsector=&subsectors[corridor&&first.x>128*FRACUNIT?2:portal&&first.x>0?1:0];second.subsector=&subsectors[corridor&&second.x>128*FRACUNIT?2:portal&&second.x>0?1:0];
  int visible=P_CheckSight(&first,&second),mask=0;for(int i=0;i<linecount;i++)if(lines[i].validcount==validcount)mask|=1<<i;
  divline_t edge={(n/2%5-2)*16*FRACUNIT,(n/3%5-2)*16*FRACUNIT,dx[n%6]*FRACUNIT,dy[n%6]*FRACUNIT};
  fixed_t x=n%3?edge.x+FRACUNIT/2:edge.y,y=n%4?edge.y-FRACUNIT/2:edge.y;
  printf("%d %d %d %d %d %d\n",visible,sightzstart,topslope,bottomslope,mask,P_DivlineSide(x,y,&edge));
 }
}
