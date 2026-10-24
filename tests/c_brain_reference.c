// Original Icon of Sin actions, missile launch and player search. Empty
// destinations need no telefrag damage; state entry is recorded without actions.
#include <stdio.h>
#include <stdlib.h>
#include "p_local.h"
#include "doomstat.h"
#include "s_sound.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "../reference/chocolate-doom/src/doom/sounds.c"
#include "vile-info.inc"
#include "vile-states.inc"
fixed_t viewx,viewy;
skill_t gameskill;
player_t players[MAXPLAYERS];boolean playeringame[MAXPLAYERS]={true,false,false,false};
mobj_t *braintargets[32];int numbraintargets=1,braintargeton;
static mobj_t actor,target,hero,spawned[70];
static int count,removed,visible,sound_count,sound_origins[2],sound_ids[2];
void I_Error(const char *message,...) { (void)message;abort(); }
static int object_id(mobj_t *mo) { if(!mo)return 0;if(mo==&actor)return 1;if(mo==&target)return 2;if(mo==&hero)return -1;for(int i=0;i<count;i++)if(mo==&spawned[i])return i+3;abort(); }
boolean P_CheckSight(mobj_t *a,mobj_t *b) { (void)a;(void)b;return visible; }
boolean P_SetMobjState(mobj_t *mo,statenum_t state) { mo->state=&states[state];mo->tics=mo->state->tics;return true; }
void S_StartSound(void *origin,int sound) { if(sound_count>=2)abort();int id=object_id(origin);sound_origins[sound_count]=id?10000+id:0;sound_ids[sound_count++]=sound; }
boolean P_TryMove(mobj_t *mo,fixed_t x,fixed_t y) { (void)mo;(void)x;(void)y;return true; }
void P_ExplodeMissile(mobj_t *mo) { (void)mo;abort(); }
boolean P_TeleportMove(mobj_t *mo,fixed_t x,fixed_t y) { (void)mo;(void)x;(void)y;return true; }
void P_RemoveMobj(mobj_t *mo) { if(mo!=&actor)abort();removed=1; }
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
	if(count>=70)abort();mobj_t *mo=&spawned[count++];*mo=(mobj_t){0};mo->x=x;mo->y=y;mo->z=z;mo->type=type;mo->info=&mobjinfo[type];mo->flags=mo->info->flags;mo->radius=mo->info->radius;mo->height=mo->info->height;mo->health=mo->info->spawnhealth;mo->reactiontime=gameskill==sk_nightmare?0:mo->info->reactiontime;mo->state=&states[mo->info->spawnstate];mo->tics=mo->state->tics;mo->lastlook=P_Random()&3;return mo;
}
#include "vile-angle.inc"
#include "distance.inc"
#include "spawn.inc"
#include "brain.inc"
int main(void)
{
	int counters[]={-1,0,1,2,16},ys[]={96,-128,128},tics[NUMSTATES],easy=0;for(int i=0;i<NUMSTATES;i++)tics[i]=states[i].tics;
	for(int n=0;n<4096;n++) {
		int mode=n%5;gameskill=n/37%5;for(int i=S_SARG_RUN1;i<=S_SARG_PAIN2;i++)states[i].tics=gameskill==sk_nightmare?tics[i]>>1:tics[i];
		actor=(mobj_t){0};target=(mobj_t){0};hero=(mobj_t){0};actor.type=mode<2?MT_SPAWNSHOT:MT_BOSSSPIT;actor.info=&mobjinfo[actor.type];actor.state=&states[actor.info->spawnstate];actor.tics=actor.state->tics;actor.flags=actor.info->flags;actor.x=-64*FRACUNIT;actor.y=96*FRACUNIT;actor.z=16*FRACUNIT;actor.reactiontime=mode<2?counters[n/11%5]:0;
		target.type=MT_BOSSTARGET;target.info=&mobjinfo[target.type];target.x=128*FRACUNIT;target.y=ys[n/7%3]*FRACUNIT;target.z=n/17%2?80*FRACUNIT:0;actor.target=n/13%2?&target:NULL;
		hero.x=hero.y=-192*FRACUNIT;hero.health=n/19%2?100:0;players[0]=(player_t){0};players[0].health=hero.health;players[0].mo=&hero;visible=n/23%2;count=removed=sound_count=0;braintargets[0]=&target;braintargeton=0;
		M_ClearRandom();prndindex=(n*37+n/7)%256;
		if(mode==0)A_SpawnFly(&actor);if(mode==1)A_SpawnSound(&actor);if(mode==2)A_BrainExplode(&actor);if(mode==3)A_BrainScream(&actor);if(mode==4){A_BrainSpit(&actor);easy^=1;}
		printf("%d %d %d %d %d %d",n,mode==4?easy:actor.reactiontime,removed,prndindex,count,sound_count);
		for(int i=0;i<count;i++){mobj_t *m=&spawned[i];printf(" %d %d %d %d %d %d %d %u %d %ld %d %d %d %d",m->type,m->x,m->y,m->z,m->momx,m->momy,m->momz,m->angle,m->flags,m->state-states,m->tics,m->reactiontime,m->lastlook,object_id(m->target));}
		for(int i=0;i<sound_count;i++)printf(" %d %s",sound_origins[i],S_sfx[sound_ids[i]].name);putchar('\n');
	}
	return 0;
}
