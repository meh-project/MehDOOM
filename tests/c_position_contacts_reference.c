// Actual position, thing/line contact, block iterator and health-bonus touch
// routines in an axis-aligned room. Other attacks and item types abort.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/m_misc.h"
#define MF_SOLID 2
#define MF_SPECIAL 1
#define MF_SHOOTABLE 4
#define MF_PICKUP 0x800
#define MF_NOCLIP 0x1000
#define MF_SKULLFLY 0x1000000
#define MF_MISSILE 0x10000
#define MF_COUNTITEM 0x800000
#define ML_BLOCKING 1
#define ML_BLOCKMONSTERS 2
#define MAXRADIUS (32*FRACUNIT)
#define MAXSPECIALCROSS_ORIGINAL 8
#define MAPBLOCKSHIFT 23
#define BONUSADD 6
#define DEH_String(x) (x)
#define GOTHTHBONUS "HEALTH BONUS"
enum {BOXTOP,BOXBOTTOM,BOXLEFT,BOXRIGHT,MT_PLAYER,MT_KNIGHT,MT_BRUISER,SPR_BON1,sfx_itemup};
typedef struct { fixed_t x,y; } vertex_t;
typedef struct { fixed_t floorheight,ceilingheight; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
typedef struct { vertex_t *v1,*v2; fixed_t bbox[4]; int flags,special,validcount,sidenum[2]; sector_t *frontsector,*backsector; } line_t;
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *mo; int health,bonuscount,itemcount; const char *message; } player_t;
struct mobj_s { fixed_t x,y,z,radius,height,momx,momy,momz; int id,flags,type,sprite,health,removed,cell; player_t *player; mobj_t *target,*bnext,*bprev; struct { int damage,spawnstate; } *info; };
static player_t players[1];static int consoleplayer,deh_max_health=200,deh_species_infighting;
static mobj_t objects[7],*blocklinks[16],*tmthing;static sector_t sector={0,128*FRACUNIT};static subsector_t sub={&sector};
static vertex_t vertices[]={{-256*FRACUNIT,-256*FRACUNIT},{-256*FRACUNIT,256*FRACUNIT},{256*FRACUNIT,256*FRACUNIT},{256*FRACUNIT,-256*FRACUNIT}};
static line_t lines[4],*ceilingline,*spechit[16];static int numspechit,validcount,tmflags,sounds,trace;
static fixed_t tmx,tmy,tmbbox[4],tmfloorz,tmceilingz,tmdropoffz,openrange,opentop,openbottom,lowfloor;
static fixed_t bmaporgx=-256*FRACUNIT,bmaporgy=-256*FRACUNIT;static int bmapwidth=4,bmapheight=4;
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y){(void)x;(void)y;return &sub;}
static int P_BoxOnLineSide(fixed_t *box,line_t *line){(void)box;(void)line;return -1;}
static void unlink_thing(mobj_t *mo){if(mo->cell<0)return;if(mo->bprev)mo->bprev->bnext=mo->bnext;else blocklinks[mo->cell]=mo->bnext;if(mo->bnext)mo->bnext->bprev=mo->bprev;mo->cell=-1;}
static void link_thing(mobj_t *mo){unlink_thing(mo);int x=(mo->x-bmaporgx)>>23,y=(mo->y-bmaporgy)>>23;if((mo->flags&16)||x<0||x>=4||y<0||y>=4)return;mo->cell=y*4+x;mo->bprev=NULL;mo->bnext=blocklinks[mo->cell];if(mo->bnext)mo->bnext->bprev=mo;blocklinks[mo->cell]=mo;}
static void P_RemoveMobj(mobj_t *mo){mo->removed=1;trace=trace*10+mo->id;unlink_thing(mo);}
static void S_StartSound(void *origin,int sound){(void)origin;(void)sound;sounds++;}
static int P_Random(void){abort();}
static void P_DamageMobj(mobj_t *a,mobj_t *b,mobj_t *c,int damage){(void)a;(void)b;(void)c;(void)damage;abort();}
static void P_SetMobjState(mobj_t *mo,int state){(void)mo;(void)state;abort();}
static void SpechitOverrun(line_t *line){(void)line;abort();}
static boolean P_BlockLinesIterator(int x,int y,boolean (*func)(line_t*)){if(x<0||x>=4||y<0||y>=4)return true;for(int i=0;i<4;i++){if(lines[i].validcount==validcount)continue;lines[i].validcount=validcount;if(!func(&lines[i]))return false;}return true;}
#include "position-services.inc"
#include "touch-bonus.inc"
#include "position.inc"
int main(void)
{
	int offsets[]={-48,-24,-1,0,1,24,48},heights[]={-9,-8,0,14,56,57},flags[]={0,1,2,3,4,17};
	for(int n=0;n<4096;n++){
		memset(objects,0,sizeof(objects));memset(blocklinks,0,sizeof(blocklinks));memset(players,0,sizeof(players));memset(lines,0,sizeof(lines));validcount=trace=sounds=0;
		for(int i=0;i<4;i++){line_t *l=&lines[i];l->v1=&vertices[i];l->v2=&vertices[(i+1)%4];l->frontsector=&sector;l->sidenum[1]=-1;l->bbox[BOXLEFT]=l->v1->x<l->v2->x?l->v1->x:l->v2->x;l->bbox[BOXRIGHT]=l->v1->x>l->v2->x?l->v1->x:l->v2->x;l->bbox[BOXBOTTOM]=l->v1->y<l->v2->y?l->v1->y:l->v2->y;l->bbox[BOXTOP]=l->v1->y>l->v2->y?l->v1->y:l->v2->y;}
		fixed_t x=(n%5==0?250:n%3==0?-128:0)*FRACUNIT,y=32*FRACUNIT;
		mobj_t *p=&objects[0];p->cell=-1;p->id=-1;p->x=-128*FRACUNIT;p->y=y;p->z=(n/7%4)*8*FRACUNIT;p->height=(n/11%2?14:56)*FRACUNIT;p->radius=(n/13%3)*8*FRACUNIT;p->flags=MF_PICKUP|MF_SOLID|MF_SHOOTABLE;p->player=&players[0];players[0].mo=p;players[0].health=p->health=n/17%3?100:0;players[0].bonuscount=n%23;link_thing(p);
		for(int i=0;i<6;i++){mobj_t *a=&objects[i+1];a->cell=-1;a->id=i+1;a->x=x+offsets[(n/(i+1)+i)%7]*FRACUNIT;a->y=y+offsets[(n/(i+2)+i*2)%7]*FRACUNIT;a->z=p->z+heights[(n/(i+3)+i)%6]*FRACUNIT;a->radius=((n+i)%3+1)*8*FRACUNIT;a->sprite=SPR_BON1;a->flags=flags[(n/(i+4)+i)%6]|((n+i)%2?MF_COUNTITEM:0);link_thing(a);}
		link_thing(&objects[n%6+1]);int fits=P_CheckPosition(p,x,y),mask=0;for(int i=1;i<7;i++)if(objects[i].removed)mask|=1<<(i-1);
		printf("%d %d %d %d %d %d %d %d\n",n,fits,players[0].health,players[0].bonuscount,players[0].itemcount,mask,trace,sounds);
	}
	return 0;
}
