// Actual teleport move/stomp and native block-list services. Controlled damage
// retains the death-duration draw; NPC death sounds expose visitation order.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MF_SHOOTABLE 4
#define MF_NOSECTOR 8
#define MF_NOBLOCKMAP 16
#define MAXRADIUS (32*FRACUNIT)
#define MAPBLOCKSHIFT 23
#define LINKED_LIST_CHECK_NO_CYCLE(...) ((void)0)
enum { BOXTOP,BOXBOTTOM,BOXLEFT,BOXRIGHT };
typedef struct mobj_s mobj_t;
typedef struct { fixed_t floorheight,ceilingheight;mobj_t *thinglist; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
typedef struct { int unused; } line_t;
struct mobj_s { fixed_t x,y,z,radius,height,floorz,ceilingz;int flags,health,tics,id;void *player;mobj_t *snext,*sprev,*bnext,*bprev;subsector_t *subsector; };
static fixed_t bmaporgx=-256*FRACUNIT,bmaporgy=-256*FRACUNIT;
static int bmapwidth=4,bmapheight=4,gamemap,validcount,numspechit,tmflags,trace,kills;
static fixed_t tmx,tmy,tmbbox[4],tmfloorz,tmceilingz,tmdropoffz;
static mobj_t objects[8],*blocklinks[16],*tmthing;
static line_t *ceilingline;
static sector_t sector={0,128*FRACUNIT};static subsector_t sub={&sector};
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y) { (void)x;(void)y;return &sub; }
#include "blocks.inc"
static void P_DamageMobj(mobj_t *victim,mobj_t *inflictor,mobj_t *source,int damage) {
	if(inflictor!=tmthing || source!=tmthing || damage!=10000)abort();if(victim->health<=0)return;
	victim->health=victim->player?0:victim->health-damage;victim->flags&=~MF_SHOOTABLE;
	if(!victim->player){trace=trace*10+victim->id;kills++;}victim->tics=4-(P_Random()&3);
}
#include "telefrag.inc"
int main(void)
{
	int xs[]={-300,-128,-1,0,127,255,300},ys[]={-300,-128,32,127,255,300},offsets[]={-128,-64,-32,-1,0,1,32,64,128},radii[]={0,8,16,32,64,128},flags[]={0,4,6,20,12},healths[]={100,0,-1},player_marker;
	for(int n=0;n<4096;n++) {
		memset(objects,0,sizeof objects);memset(blocklinks,0,sizeof blocklinks);trace=kills=validcount=0;numspechit=3;gamemap=n/19%2?30:1;
		fixed_t x=xs[n%7]*FRACUNIT,y=ys[n/7%6]*FRACUNIT;mobj_t *p=&objects[0];p->id=-1;p->player=&player_marker;p->x=x+offsets[n/3%9]*FRACUNIT;p->y=y+offsets[n/5%9]*FRACUNIT;p->radius=n/11%4*8*FRACUNIT;p->health=n/13%3?100:0;p->flags=MF_NOSECTOR|(p->health>0?MF_SHOOTABLE:0);p->tics=10;P_SetThingPosition(p);
		for(int i=1;i<8;i++) { mobj_t *a=&objects[i];a->id=i;a->x=i==1?-128*FRACUNIT:x+offsets[(n/(i+1)+i)%9]*FRACUNIT;a->y=i==1?-128*FRACUNIT:y+offsets[(n/(i+2)+i*2)%9]*FRACUNIT;a->radius=radii[(n+i)%6]*FRACUNIT;a->flags=(i==1?4:flags[(n/(i+3)+i)%5])|MF_NOSECTOR|0x400000;a->health=i==1?100:healths[(n/(i+2)+i)%3];a->tics=10;P_SetThingPosition(a); }
		int selected=n%8;P_UnsetThingPosition(&objects[selected]);P_SetThingPosition(&objects[selected]);
		mobj_t *mover=n/17%2?&objects[1]:p;M_ClearRandom();prndindex=(n*37+n/7)%256;int fits=P_TeleportMove(mover,x,y);
		printf("%d %d %d %d %d %d %d %d",n,fits,trace,prndindex,p->health,p->tics,numspechit,kills);
		for(int i=1;i<8;i++)printf(" %d %d",objects[i].health,objects[i].tics);putchar('\n');
	}
	return 0;
}
