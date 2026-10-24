// Original resurrection search, ordinary collision, facing and melee decisions.
// The room has axis-aligned boundary walls. State entry records original tics;
// heal/raise entry frames have no action. Normal chase and sight are controlled.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "p_local.h"
#include "doomstat.h"
#include "sounds.h"
#include "s_sound.h"
#include "m_misc.h"
#include "m_bbox.h"
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MAXSPECIALCROSS_ORIGINAL 8
#define MAXSPECIALCROSS 20
enum { DI_NODIR=8 };
#include "vile-info.inc"
#include "vile-states.inc"
GameVersion_t gameversion=exe_ultimate;
int bmapwidth=4,bmapheight=4,validcount;
fixed_t bmaporgx=-256*FRACUNIT,bmaporgy=-256*FRACUNIT,viewx,viewy;
static mobj_t *heads[16];mobj_t **blocklinks=heads;
static sector_t sector;static subsector_t sub;static vertex_t vertices[4];static line_t walls[4];line_t *lines=walls;
static mobj_t objects[6],*tmthing,*corpsehit,*vileobj;static fixed_t viletryx,viletryy;
static int tmflags,sound_origin,fallback,visible,deh_species_infighting;
int numspechit;
static fixed_t tmx,tmy,tmbbox[4],tmdropoffz;
fixed_t tmfloorz,tmceilingz;
line_t *ceilingline;line_t *spechit[MAXSPECIALCROSS];
fixed_t openrange,opentop,openbottom,lowfloor;
static fixed_t xspeed[8]={FRACUNIT,47000,0,-47000,-FRACUNIT,-47000,0,47000},yspeed[8]={0,47000,FRACUNIT,47000,0,-47000,-FRACUNIT,-47000};
static int object_id(mobj_t *mo){if(!mo)return 0;return mo==&objects[0]?-1:(int)(mo-objects);}
subsector_t *R_PointInSubsector(fixed_t x,fixed_t y){(void)x;(void)y;return &sub;}
int P_BoxOnLineSide(fixed_t *box,line_t *line){(void)box;(void)line;return -1;}
boolean P_BlockLinesIterator(int x,int y,boolean (*func)(line_t*)){if(x<0||x>=4||y<0||y>=4)return true;for(int i=0;i<4;i++){if(lines[i].validcount==validcount)continue;lines[i].validcount=validcount;if(!func(&lines[i]))return false;}return true;}
static void link_thing(mobj_t *mo){int x=(mo->x-bmaporgx)>>23,y=(mo->y-bmaporgy)>>23;if((mo->flags&MF_NOBLOCKMAP)||x<0||x>=4||y<0||y>=4)return;mo->bprev=NULL;mo->bnext=heads[y*4+x];if(mo->bnext)mo->bnext->bprev=mo;heads[y*4+x]=mo;}
void P_TouchSpecialThing(mobj_t *a,mobj_t *b){(void)a;(void)b;abort();}
#ifndef MONSTER_SPAWN_REFERENCE
void P_DamageMobj(mobj_t *a,mobj_t *b,mobj_t *c,int damage){(void)a;(void)b;(void)c;(void)damage;abort();}
#endif
boolean P_SetMobjState(mobj_t *mo,statenum_t state){if(!state)abort();mo->state=&states[state];mo->tics=states[state].tics;return true;}
#ifndef MONSTER_SPAWN_REFERENCE
void S_StartSound(void *origin,int sound){if(sound!=sfx_slop)abort();sound_origin=object_id(origin);}
#endif
static void SpechitOverrun(line_t *line){(void)line;abort();}
void A_Chase(mobj_t *actor){(void)actor;fallback=1;}
void A_FaceTarget(mobj_t*);
boolean P_CheckSight(mobj_t *a,mobj_t *b){(void)a;(void)b;return visible;}
#include "vile-angle.inc"
#include "vile-services.inc"
#include "vile-position.inc"
#include "vile-vile.inc"
static void init_world(int n)
{
	memset(objects,0,sizeof(objects));memset(heads,0,sizeof(heads));memset(walls,0,sizeof(walls));memset(&sector,0,sizeof(sector));sector.ceilingheight=(n/23%3==0?16:n/23%3==1?32:128)*FRACUNIT;sub.sector=&sector;validcount=sound_origin=fallback=0;
	vertices[0]=(vertex_t){-256*FRACUNIT,-256*FRACUNIT};vertices[1]=(vertex_t){-256*FRACUNIT,256*FRACUNIT};vertices[2]=(vertex_t){256*FRACUNIT,256*FRACUNIT};vertices[3]=(vertex_t){256*FRACUNIT,-256*FRACUNIT};
	for(int i=0;i<4;i++){line_t *l=&walls[i];l->v1=&vertices[i];l->v2=&vertices[(i+1)%4];l->frontsector=&sector;l->sidenum[1]=-1;l->bbox[BOXLEFT]=l->v1->x<l->v2->x?l->v1->x:l->v2->x;l->bbox[BOXRIGHT]=l->v1->x>l->v2->x?l->v1->x:l->v2->x;l->bbox[BOXBOTTOM]=l->v1->y<l->v2->y?l->v1->y:l->v2->y;l->bbox[BOXTOP]=l->v1->y>l->v2->y?l->v1->y:l->v2->y;}
}
static void init_object(int id,int type,fixed_t x,fixed_t y)
{
	mobj_t *mo=&objects[id];mo->type=type;mo->info=&mobjinfo[type];mo->x=x;mo->y=y;mo->height=mo->info->height;mo->radius=mo->info->radius;mo->flags=mo->info->flags;mo->health=mo->info->spawnhealth;mo->state=&states[mo->info->spawnstate];mo->tics=mo->state->tics;mo->subsector=&sub;mo->ceilingz=sector.ceilingheight;
}
static void melee_samples(void)
{
	int types[]={MT_PLAYER,MT_TROOP,MT_SHADOWS,MT_FATSO,MT_SPIDER};
	for(int n=0;n<4096;n++){
		init_world(46);int type=types[n%5];init_object(1,MT_TROOP,0,0);init_object(2,type,0,0);mobj_t *a=&objects[1],*t=&objects[2];fixed_t range=MELEERANGE-20*FRACUNIT+t->info->radius;
		fixed_t distances[]={0,range-1,range,range+1,range-8*FRACUNIT};t->x=distances[n/5%5];t->y=(n/25%3)*8*FRACUNIT;if(n&1)t->x=-t->x;t->radius=n/7%2?0:2*t->info->radius;t->height=n/11%2?0:t->info->height;t->health=n/13%3==0?-10:n/13%3==1?0:100;a->target=n%11? t:NULL;visible=n/17%3!=0;
		printf("%d %d\n",n,P_CheckMeleeRange(a));
	}
}
int main(int argc,char **argv)
{
	if(argc>1&&!strcmp(argv[1],"melee")){melee_samples();return 0;}
	int starts[]={-128,-32,120,240},offsets[]={-68,-41,-40,-1,0,1,40,41,68},types[]={MT_TROOP,MT_SHADOWS,MT_BRUISER,MT_FATSO,MT_SKULL};
	for(int n=0;n<4096;n++){
		init_world(n);init_object(0,MT_PLAYER,-192*FRACUNIT,-192*FRACUNIT);link_thing(&objects[0]);init_object(1,MT_VILE,starts[n/9%4]*FRACUNIT,32*FRACUNIT);mobj_t *a=&objects[1];a->movedir=n%9;a->radius=n/31%2?0:a->radius;a->flags|=MF_AMBUSH;a->target=&objects[0];link_thing(a);int direction=a->movedir==8?0:a->movedir;fixed_t x=a->x+a->info->speed*xspeed[direction],y=a->y+a->info->speed*yspeed[direction];
		for(int i=0;i<3;i++){int id=i+2;init_object(id,types[(n/7+i)%5],x+offsets[(n/(i+1)+i)%9]*FRACUNIT,y+offsets[(n/(i+2)+i*2)%9]*FRACUNIT);mobj_t *c=&objects[id];c->flags=(c->flags&~(MF_SOLID|MF_SHOOTABLE|MF_FLOAT|MF_SKULLFLY|MF_NOGRAVITY))|MF_CORPSE|MF_DROPOFF;c->height/=4;c->health=-10;c->tics=n/(i+4)%7==0?3:-1;c->target=&objects[0];c->z=n/29%2?64*FRACUNIT:0;c->momx=(i+1)*FRACUNIT;c->momy=-(i+1)*FRACUNIT;c->momz=(n%3-1)*FRACUNIT;if(n/(i+3)%5==0)c->radius=c->height=0;if(n/(i+5)%11==0)c->flags|=MF_NOBLOCKMAP;link_thing(c);}
		init_object(5,MT_BARREL,n/19%3?objects[2].x:-192*FRACUNIT,n/19%3?objects[2].y:192*FRACUNIT);link_thing(&objects[5]);M_ClearRandom();prndindex=n%256;A_VileChase(a);int raised=fallback?0:object_id(corpsehit);
		printf("%d %d %u %d %d %d %d %ld %d",n,raised,a->angle,a->flags,object_id(a->target),prndindex,sound_origin,a->state-states,a->tics);
		for(int i=2;i<5;i++){mobj_t *c=&objects[i];printf(" %d %d %d %d %ld %d %d %d %d %d",c->height,c->radius,c->health,c->flags,c->state-states,c->tics,object_id(c->target),c->momx,c->momy,c->momz);}putchar('\n');
	}
	return 0;
}
