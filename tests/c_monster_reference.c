/* Actual pinned decision routines, with controlled sight and state-entry sinks. */
#include <stdio.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MF_JUSTHIT 64
#define MF_AMBUSH 32
#define MF_SHOOTABLE 4
#define MELEERANGE (64*FRACUNIT)
enum {MT_TROOP,MT_VILE,MT_UNDEAD,MT_CYBORG,MT_SPIDER,MT_SKULL,MT_POSSESSED};
enum {sfx_posit1=100,sfx_posit2,sfx_posit3,sfx_bgsit1,sfx_bgsit2};
typedef struct { int meleestate,seesound,seestate; } mobjinfo_t;
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *soundtarget; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
struct mobj_s { fixed_t x,y;angle_t angle;int flags,reactiontime,type,lastlook,threshold,id;mobjinfo_t *info;mobj_t *target;subsector_t *subsector; };
typedef struct { int health;mobj_t *mo; } player_t;
static player_t players[4];static boolean playeringame[4]={true,false,false,false};
static int visible,awakened;static fixed_t viewx,viewy;
#include "monster-angle.inc"
static boolean P_CheckSight(mobj_t *actor,mobj_t *target) { return visible; }
static void S_StartSound(mobj_t *actor,int sound) { }
static void P_SetMobjState(mobj_t *actor,int state) { awakened=1; }
#include "monster-reference.inc"
int main(void) {
 int distances[]={0,1,10,63,64,65,127,128,195,196,197,259,260,511,512,896,897,959,960,961,2048,4096};int sides[]={0,10,64,128,256};int melee[]={1,0,1,0,0,0,0};
 for(int n=0;n<8192;n++) {
  mobj_t actor={0},hero={0},decoy={0};mobjinfo_t info={melee[n%7],0,1};sector_t sector={NULL};subsector_t sub={&sector};
  hero.id=-1;hero.flags=MF_SHOOTABLE;decoy.id=2;hero.x=distances[n/7%22]*FRACUNIT;hero.y=sides[n/11%5]*FRACUNIT;
  if(n&1)hero.x=-hero.x;if(n&2)hero.y=-hero.y;
  actor.id=1;actor.type=n%7;actor.info=&info;actor.target=&hero;actor.subsector=&sub;actor.reactiontime=n/13%3==0?0:n/13%3==1?1:8;actor.flags=n/19%2?MF_JUSTHIT:0;visible=n/17%3!=0;
  players[0]=(player_t){100,&hero};M_ClearRandom();for(int i=0;i<n/7%256;i++)P_Random();
  int allowed=P_CheckMissileRange(&actor);printf("%d %d %d",allowed,!!(actor.flags&MF_JUSTHIT),prndindex);
  players[0].health=n/29%4?100:0;hero.flags=players[0].health>0?MF_SHOOTABLE:0;actor.angle=(angle_t)(n/23%16)*(ANG90/4);actor.lastlook=n/37%4;
  mobj_t *initial=n/53%3==0?NULL:n/53%3==1?&hero:&decoy;actor.target=initial;
  int found=P_LookForPlayers(&actor,n/47%2);printf(" %d %d %d",found,actor.target?actor.target->id:0,actor.lastlook);
  actor.lastlook=n/37%4;actor.target=initial;actor.threshold=79;actor.flags=n/43%2?MF_AMBUSH:0;sector.soundtarget=n/41%2?&hero:NULL;awakened=0;A_Look(&actor);
  printf(" %d %d %d %d %d\n",awakened,actor.target?actor.target->id:0,actor.lastlook,actor.threshold,prndindex);
 }
}
