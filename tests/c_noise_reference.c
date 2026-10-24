/* Actual pinned flood routines; only P_LineOpening is supplied by this graph
 * fixture. Real BSP sectors and closed doors are also exercised in Meh. */
#include <stdio.h>
#define ML_TWOSIDED 4
#define ML_SOUNDBLOCK 64
typedef struct mobj_s mobj_t;
typedef struct sector_s sector_t;
typedef struct line_s { int flags,sidenum[2];sector_t *frontsector,*backsector; } line_t;
typedef struct { sector_t *sector; } side_t;
struct sector_s { int validcount,soundtraversed,linecount,floor,ceiling;line_t *lines[12];mobj_t *soundtarget; };
typedef struct { sector_t *sector; } subsector_t;
struct mobj_s { int id;subsector_t *subsector; };
static int validcount,openrange;static mobj_t *soundtarget;static side_t sides[8];
static void P_LineOpening(line_t *line) {
 sector_t *a=line->frontsector,*b=line->backsector;
 int top=a->ceiling<b->ceiling?a->ceiling:b->ceiling,bottom=a->floor>b->floor?a->floor:b->floor;
 openrange=top-bottom;
}
#include "noise-reference.inc"
int main(void) {
 int edges[][2]={{0,1},{1,2},{2,3},{3,4},{4,5},{5,6},{6,7},{7,0},{0,4},{1,5},{2,6},{3,7}};
 int floors[]={0,16,64},ceilings[]={0,32,80,128};
 for(int n=0;n<4096;n++) {
  sector_t sectors[8]={0};line_t lines[12];subsector_t sub={0};mobj_t emitter={0,&sub},hero={-1,NULL},decoy={1,NULL};validcount=0;
  for(int i=0;i<8;i++) { sector_t *s=&sectors[i];sides[i].sector=s;s->floor=floors[(n/7+i)%3];s->ceiling=ceilings[(n/5+i/2)%4];int id=(n/29+i)%3-1;s->soundtarget=id==-1?&hero:id==1?&decoy:NULL; }
  for(int i=0;i<12;i++) { int a=edges[i][0],b=edges[i][1];lines[i]=(line_t){((n/11+i)%5?4:0)|((n/3+i*3)%4==0?64:0),{a,b},&sectors[a],&sectors[b]};sectors[a].lines[sectors[a].linecount++]=&lines[i];sectors[b].lines[sectors[b].linecount++]=&lines[i]; }
  for(int phase=0;phase<2;phase++) {
   sub.sector=&sectors[(n+phase*3)%8];mobj_t *target=(n/13+phase)%2?&hero:&decoy;P_NoiseAlert(target,&emitter);
   for(int i=0;i<8;i++) printf("%s%d %d",i?" ":"",sectors[i].soundtarget?sectors[i].soundtarget->id:0,sectors[i].validcount==validcount?sectors[i].soundtraversed:0);
   puts("");lines[n/17%12].flags^=4;
  }
 }
}
