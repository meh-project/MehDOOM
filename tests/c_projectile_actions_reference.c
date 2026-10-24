// Actual melee/projectile actions and missile launch/check routines. Collision
// succeeds in this fixture; non-shootable targets cannot take melee damage.
// Allocation retains original metadata, state clocks and the lastlook draw.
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
GameVersion_t gameversion=exe_ultimate;
static mobj_t actor,target,missiles[2];
static int count,sound_count,sound_origins[2],sound_ids[2],visible;
boolean P_CheckSight(mobj_t *a,mobj_t *b) { (void)a;(void)b;return visible; }
void P_DamageMobj(mobj_t *a,mobj_t *b,mobj_t *c,int damage) { (void)b;(void)c;(void)damage;if(a!=&target || (a->flags&MF_SHOOTABLE))abort(); }
void S_StartSound(void *origin,int sound) { if(sound_count>=2)abort();sound_origins[sound_count]=origin==&actor?10001:origin==&missiles[0]?10003:origin==&missiles[1]?10004:-99;sound_ids[sound_count++]=sound; }
boolean P_TryMove(mobj_t *mo,fixed_t x,fixed_t y) { (void)mo;(void)x;(void)y;return true; }
void P_ExplodeMissile(mobj_t *mo) { (void)mo;abort(); }
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
	if(count>=2)abort();mobj_t *mo=&missiles[count++];*mo=(mobj_t){0};mo->x=x;mo->y=y;mo->z=z;mo->type=type;mo->info=&mobjinfo[type];mo->flags=mo->info->flags;mo->state=&states[mo->info->spawnstate];mo->tics=mo->state->tics;P_Random();return mo;
}
#include "vile-angle.inc"
#include "distance.inc"
#include "spawn.inc"
#include "actions.inc"
int main(void)
{
	void (*actions[])(mobj_t *)={A_TroopAttack,A_HeadAttack,A_BruisAttack,A_CyberAttack,A_BspiAttack,A_SkelMissile,A_SkelWhoosh,A_SkelFist,A_FatRaise,A_FatAttack1,A_FatAttack2,A_FatAttack3};
	int types[]={MT_TROOP,MT_HEAD,MT_BRUISER,MT_CYBORG,MT_BABY,MT_UNDEAD,MT_UNDEAD,MT_UNDEAD,MT_FATSO,MT_FATSO,MT_FATSO,MT_FATSO};
	int ranges[]={0,1,43,63,64,65,128,224},heights[]={0,80,160},healths[]={100,0,-20};
	for(int n=0;n<8192;n++) {
		int action=n%12;actor=(mobj_t){0};target=(mobj_t){0};actor.type=types[action];actor.info=&mobjinfo[actor.type];actor.x=-96*FRACUNIT;actor.y=-64*FRACUNIT;actor.z=(n/17%3)*16*FRACUNIT;actor.height=actor.info->height;actor.flags=MF_AMBUSH;actor.angle=(angle_t)(n%16)*(ANG45/2);
		target.type=MT_TROOP;target.info=&mobjinfo[MT_TROOP];target.radius=target.info->radius;target.height=target.info->height;target.x=actor.x+ranges[n/12%8]*FRACUNIT;target.y=actor.y+(n/96%3)*16*FRACUNIT;target.z=heights[n/288%3]*FRACUNIT;target.health=healths[n/864%3];target.flags=n/61%2?MF_SHADOW:0;actor.target=n/37%4?&target:NULL;
		visible=n/29%2;count=sound_count=0;int fast=n/1024%2;
		mobjinfo[MT_TROOPSHOT].speed=mobjinfo[MT_HEADSHOT].speed=(fast?20:10)*FRACUNIT;mobjinfo[MT_BRUISERSHOT].speed=(fast?20:15)*FRACUNIT;
		M_ClearRandom();prndindex=(n*37+n/7)%256;actions[action](&actor);
		printf("%d %u %d %d %d %d %d",n,actor.angle,actor.flags,actor.z,prndindex,count,sound_count);
		for(int i=0;i<2;i++){mobj_t *m=&missiles[i];if(i>=count){for(int j=0;j<11;j++)printf(" 0");continue;}printf(" %d %d %d %d %d %d %d %u %d %d %d",m->type,m->x,m->y,m->z,m->momx,m->momy,m->momz,m->angle,m->tics,m->target==&actor?1:0,m->tracer==&target?2:0);}
		for(int i=0;i<2;i++)printf(" %d %s",i<sound_count?sound_origins[i]:0,i<sound_count?S_sfx[sound_ids[i]].name:"-");putchar('\n');
	}
	return 0;
}
