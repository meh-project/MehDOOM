// Execute the original action routines with real actor/sound metadata and random
// tables. Sight is controlled; state entry and sound starts are recorded sinks.
// Hitscan traces hit a closed room's plain walls. Actual puff actions retain
// impact random draws; no shootable targets are present along these traces.
#include <stdio.h>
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
GameMode_t gamemode;
fixed_t viewx,viewy;
static mobj_t actor,target;
static int visible,entered,sound_count,sound_id,sound_origin,shot_count;
fixed_t attackrange;
boolean P_CheckSight(mobj_t *a,mobj_t *b) { (void)a;(void)b;return visible; }
boolean P_SetMobjState(mobj_t *a,statenum_t state) { if(a!=&actor || state!=a->info->seestate)abort();entered=1;return true; }
void S_StartSound(void *origin,int sound) { sound_count++;sound_id=sound;sound_origin=origin==&actor?10001:origin==NULL?0:-99; }
fixed_t P_AimLineAttack(mobj_t *source,angle_t angle,fixed_t range) { (void)angle;if(source!=&actor || range!=MISSILERANGE)abort();return 0; }
void P_LineAttack(mobj_t *source,angle_t angle,fixed_t range,fixed_t slope,int damage) { (void)angle;(void)slope;(void)damage;if(source!=&actor || range!=MISSILERANGE)abort();attackrange=range;shot_count++;P_SpawnPuff(0,0,0); }
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) { static mobj_t effect;if(type!=MT_PUFF)abort();effect=(mobj_t){0};effect.x=x;effect.y=y;effect.z=z;effect.state=&states[mobjinfo[type].spawnstate];effect.tics=effect.state->tics;P_Random();return &effect; }
#include "vile-angle.inc"
#include "actions.inc"
#include "puff.inc"
int main(void)
{
	int healths[]={100,-1,-50,-51};void (*actions[])(mobj_t *)={A_CPosRefire,A_SpidRefire,A_Scream,A_XScream,A_Pain,A_PlayerScream,A_PosAttack,A_SPosAttack,A_CPosAttack};
	for(int n=0;n<4096;n++) {
		actor=(mobj_t){0};target=(mobj_t){0};actor.type=n/9%NUMMOBJTYPES;actor.info=&mobjinfo[actor.type];actor.flags=MF_AMBUSH;actor.health=healths[n/17%4];actor.angle=(angle_t)(n%16)*(ANG45/2);
		int mode=n/60%4;target.health=mode==1?100:mode==2?0:-10;target.x=128*FRACUNIT;target.y=64*FRACUNIT;target.flags=MF_SHOOTABLE;if(n/240%2)target.flags|=MF_SHADOW;actor.target=mode?&target:NULL;
		visible=n/480%2;gamemode=n/960%2?commercial:retail;entered=sound_count=sound_origin=shot_count=0;sound_id=sfx_None;M_ClearRandom();prndindex=(n*37+n/7)%256;
		actions[n%9](&actor);
		printf("%d %d %u %d %d %d %d %d %d %s\n",n,actor.type,actor.angle,actor.flags,prndindex,entered,sound_count,sound_origin,shot_count,sound_count?S_sfx[sound_id].name:"-");
	}
	return 0;
}
