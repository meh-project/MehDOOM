/* Actual pinned radius attack and block iterator. Damage callbacks record
 * amounts and perform controlled, once-only re-links; sight is unobstructed
 * inside the fixture's single sector unless its REJECT bit is set. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define MF_SHOOTABLE 4
#define MF_NOSECTOR 8
#define MF_NOBLOCKMAP 16
#define MAPBLOCKSHIFT 23
#define MAXRADIUS (32*FRACUNIT)
#define LINKED_LIST_CHECK_NO_CYCLE(...) ((void)0)
enum {MT_PLAYER,MT_CYBORG,MT_SPIDER,MT_TROOP,MT_ROCKET,MT_BARREL};
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *thinglist; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
struct mobj_s { fixed_t x,y,z,height,radius;int flags,type,id;mobj_t *snext,*sprev,*bnext,*bprev;subsector_t *subsector; };
static fixed_t bmaporgx=-512*FRACUNIT,bmaporgy=-512*FRACUNIT;
static int bmapwidth=8,bmapheight=8;
static mobj_t *blocklinks[64],objects[9],*bombsource,*bombspot;
static int bombdamage,rejected,mutation,selected,moved,count,events[256][2];
static sector_t sector;static subsector_t sub={&sector};
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y) { return &sub; }
#include "radius-blocks.inc"
static boolean P_CheckSight(mobj_t *first,mobj_t *second) { if(second!=&objects[8])abort();return !rejected; }
static void P_DamageMobj(mobj_t *target,mobj_t *spot,mobj_t *source,int damage) {
 if(spot!=&objects[8]||source!=&objects[0]||count>=256)abort();events[count][0]=target->id;events[count++][1]=damage;
 if(!moved&&mutation&&target==&objects[selected]) {
  moved=1;mobj_t *next=target->bnext;P_UnsetThingPosition(target);
  if(mutation==4){if(next){P_UnsetThingPosition(next);P_SetThingPosition(next);}return;}
  if(mutation==2)target->x+=128*FRACUNIT;
  if(mutation==3){target->x-=128*FRACUNIT;target->y+=128*FRACUNIT;}
  P_SetThingPosition(target);
 }
}
#include "radius-reference.inc"
int main(void) {
 int damages[]={1,32,70,128,160,256},radii[]={16,20,32,64};
 for(int n=0;n<8192;n++) {
  memset(blocklinks,0,sizeof(blocklinks));memset(objects,0,sizeof(objects));count=moved=0;rejected=n/29%2;mutation=n/13%5;selected=n/17%9;
  for(int i=0;i<8;i++) {
   mobj_t *obj=&objects[i];obj->id=i?i:-1;obj->type=i?(n+i)%7==0?MT_CYBORG:(n+i)%7==1?MT_SPIDER:MT_TROOP:MT_PLAYER;
   obj->x=((n+i*3)%17-8)*64*FRACUNIT;obj->y=((n/3+i*5)%17-8)*64*FRACUNIT;obj->height=56*FRACUNIT;obj->radius=(i?radii[(n+i)%4]:16)*FRACUNIT;
   obj->flags=MF_NOSECTOR|(i&&(n+i)%5==0?0:MF_SHOOTABLE)|(i&&(n+i)%11==0?MF_NOBLOCKMAP:0);P_SetThingPosition(obj);
  }
  mobj_t *spot=&objects[8];spot->id=8;spot->x=(n%7-3)*64*FRACUNIT;spot->y=(n/7%7-3)*64*FRACUNIT;spot->z=32*FRACUNIT;spot->radius=10*FRACUNIT;
  spot->type=n/23%5==0?MT_BARREL:MT_ROCKET;spot->height=(spot->type==MT_BARREL?42:8)*FRACUNIT;spot->flags=MF_NOSECTOR|(spot->type==MT_BARREL?MF_SHOOTABLE:MF_NOBLOCKMAP);P_SetThingPosition(spot);
  P_RadiusAttack(spot,&objects[0],damages[n/31%6]);printf("%d",count);
  for(int i=0;i<count;i++)printf(" %d %d",events[i][0],events[i][1]);printf(" %d\n",moved);
 }
}
