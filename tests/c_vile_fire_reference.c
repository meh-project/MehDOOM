// Original fire actions with real metadata and angle/random tables. Sight is
// controlled; non-shootable victims and empty blast surroundings take no damage.
#include <stdio.h>
#include <stdlib.h>
#include "p_local.h"
#include "s_sound.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "../reference/chocolate-doom/src/doom/sounds.c"
#include "vile-info.inc"
#include "vile-states.inc"
fixed_t viewx,viewy;
static mobj_t caster,victim,fire,spawned;
static int visible,count,sound_count,sound_origin,sound_id;
static int object_id(mobj_t *mo) { if(!mo)return 0;if(mo==&caster)return 1;if(mo==&victim)return 2;if(mo==&fire)return 3;if(mo==&spawned)return 4;abort(); }
boolean P_CheckSight(mobj_t *a,mobj_t *b) { if(a!=&caster || b!=&victim)abort();return visible; }
void P_UnsetThingPosition(mobj_t *mo) { if(mo!=&fire && mo!=&spawned)abort(); }
void P_SetThingPosition(mobj_t *mo) { if(mo!=&fire && mo!=&spawned)abort(); }
void P_DamageMobj(mobj_t *mo,mobj_t *inflictor,mobj_t *source,int damage) { if(mo!=&victim || inflictor!=&caster || source!=&caster || damage!=20 || (mo->flags&MF_SHOOTABLE))abort(); }
void P_RadiusAttack(mobj_t *mo,mobj_t *source,int damage) { if((mo!=&fire && mo!=&spawned) || source!=&caster || damage!=70)abort(); }
void S_StartSound(void *origin,int sound) { if(sound_count++)abort();sound_origin=10000+object_id(origin);sound_id=sound; }
mobj_t *P_SubstNullMobj(mobj_t *mo) { if(!mo)abort();return mo; }
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) { if(count++ || type!=MT_FIRE)abort();spawned=(mobj_t){0};spawned.x=x;spawned.y=y;spawned.z=z;spawned.type=type;spawned.info=&mobjinfo[type];spawned.flags=spawned.info->flags;spawned.state=&states[spawned.info->spawnstate];spawned.tics=spawned.state->tics;spawned.lastlook=P_Random()&3;return &spawned; }
#include "vile-angle.inc"
#include "fire.inc"
int main(void)
{
	int types[]={MT_TROOP,MT_BRUISER,MT_BABY,MT_PLAYER},xs[]={-192,0,128},ys[]={16,96,-128},zs[]={0,32,160},healths[]={100,0,-10};
	void (*actions[])(mobj_t *)={A_VileTarget,A_Fire,A_StartFire,A_FireCrackle,A_VileAttack,A_VileStart};
	for(int n=0;n<4096;n++) {
		caster=(mobj_t){0};victim=(mobj_t){0};fire=(mobj_t){0};caster.type=MT_VILE;caster.info=&mobjinfo[MT_VILE];caster.x=-128*FRACUNIT;caster.y=-64*FRACUNIT;caster.angle=(angle_t)(n%16)*(ANG45/2);caster.flags=MF_AMBUSH;
		victim.type=types[n/6%4];victim.info=&mobjinfo[victim.type];victim.x=xs[n/24%3]*FRACUNIT;victim.y=ys[n/72%3]*FRACUNIT;victim.z=zs[n/216%3]*FRACUNIT;victim.height=victim.info->height;victim.health=healths[n/648%3];victim.angle=(angle_t)(n/7%16)*(ANG45/2);victim.flags=n/13%2?MF_SHADOW:0;victim.momz=(n/17%3-1)*FRACUNIT;
		caster.target=n/19%4?&victim:NULL;caster.tracer=n/23%2?&fire:NULL;fire.type=MT_FIRE;fire.info=&mobjinfo[MT_FIRE];fire.x=-32*FRACUNIT;fire.y=64*FRACUNIT;fire.z=8*FRACUNIT;fire.flags=fire.info->flags;fire.state=&states[fire.info->spawnstate];fire.tics=fire.state->tics;fire.target=&caster;fire.tracer=caster.target;
		visible=n/29%2;count=sound_count=sound_origin=0;sound_id=sfx_None;M_ClearRandom();prndindex=(n*37+n/7)%256;
		actions[n%6](n%6>=1 && n%6<=3?&fire:&caster);
		printf("%d %u %d %d %d %d %d %d",n,caster.angle,caster.flags,prndindex,object_id(caster.tracer),victim.momz,count,sound_count);
		printf(" %d %d %d %ld %d %d %d %d",fire.x,fire.y,fire.z,fire.state-states,fire.tics,fire.flags,object_id(fire.target),object_id(fire.tracer));
		if(count)printf(" %d %d %d %ld %d %d %d %d %d",spawned.x,spawned.y,spawned.z,spawned.state-states,spawned.tics,spawned.flags,spawned.lastlook,object_id(spawned.target),object_id(spawned.tracer));else for(int i=0;i<9;i++)printf(" 0");
		printf(" %d %s\n",sound_origin,sound_count?S_sfx[sound_id].name:"-");
	}
	return 0;
}
