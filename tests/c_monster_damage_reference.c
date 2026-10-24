// Original monster damage/death with original state metadata and immediate
// pain/scream/fall callbacks. Fixtures begin in an already-awakened state;
// chase navigation and later death actions have separate reference oracles.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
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
#include "action-names.inc"
player_t players[MAXPLAYERS];int consoleplayer;boolean netgame,automapactive;
skill_t gameskill=sk_medium;GameVersion_t gameversion=exe_ultimate;
fixed_t viewx,viewy;
static mobj_t objects[5],drop;static int drop_count,sound_count,sound_origin,sound_id;
static mobj_t *object(int id) { return id==-1?&objects[0]:id>0?&objects[id]:NULL; }
static int identity(mobj_t *p) { return p==NULL?0:p==&objects[0]?-1:(int)(p-objects); }
void I_Tactile(int a,int b,int c) { (void)a;(void)b;(void)c;abort(); }
void AM_Stop(void) { abort(); }
void P_DropWeapon(player_t *p) { (void)p;abort(); }
void S_StartSound(void *p,int sound) { if(sound_count++)abort();sound_origin=p==NULL?0:10000+identity(p);sound_id=sound; }
#include "actions.inc"
boolean P_SetMobjState(mobj_t *p,statenum_t state) {
	if(state==S_NULL)abort();p->state=&states[state];p->tics=p->state->tics;
	const char *action=actions[state];if(!strcmp(action,"A_Scream"))A_Scream(p);else if(!strcmp(action,"A_Pain"))A_Pain(p);else if(!strcmp(action,"A_Fall"))A_Fall(p);else if(!strcmp(action,"A_XScream"))A_XScream(p);else if(strcmp(action,"NULL")){fprintf(stderr,"Unexpected immediate action %s\n",action);abort();}
	if(!p->tics)abort();return true;
}
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
	if(drop_count++ || z!=ONFLOORZ)abort();drop=(mobj_t){0};drop.type=type;drop.info=&mobjinfo[type];drop.flags=drop.info->flags;drop.x=x;drop.y=y;drop.z=0;drop.tics=states[drop.info->spawnstate].tics;P_Random();return &drop;
}
#include "vile-angle.inc"
#include "damage.inc"
int main(void)
{
	int types[]={MT_POSSESSED,MT_SHOTGUY,MT_VILE,MT_UNDEAD,MT_FATSO,MT_CHAINGUY,MT_TROOP,MT_SERGEANT,MT_SHADOWS,MT_HEAD,MT_BRUISER,MT_KNIGHT,MT_SKULL,MT_SPIDER,MT_BABY,MT_CYBORG,MT_PAIN,MT_WOLFSS,MT_KEEN,MT_BARREL};int damages[]={0,1,10,30,120,1000,10000};
	for(int n=0;n<16384;n++) {
		memset(objects,0,sizeof objects);memset(players,0,sizeof players);mobj_t *v=&objects[1];v->type=types[n%20];v->info=&mobjinfo[v->type];v->flags=v->info->flags;
		int mode=n/17%6;if(mode==1)v->flags|=MF_SKULLFLY;if(mode==2)v->flags|=MF_NOCLIP;if(mode==3)v->flags&=~MF_SHOOTABLE;if(mode==4)v->flags&=~MF_COUNTKILL;if(mode==5)v->flags|=MF_COUNTKILL;
		int healths[]={v->info->spawnhealth,1,10,0,-1};v->health=healths[n/7%5];v->height=v->info->height;v->z=n/19%2*96*FRACUNIT;v->momx=3*FRACUNIT;v->momy=-2*FRACUNIT;v->momz=FRACUNIT;v->threshold=n/23%2*100;v->reactiontime=18;v->target=&objects[3];int state=v->info->seestate?v->info->seestate:v->info->spawnstate;v->state=&states[state];v->tics=v->state->tics;
		objects[0].player=&players[0];objects[0].type=MT_PLAYER;objects[0].x=128*FRACUNIT;players[0].readyweapon=n/29%2?wp_chainsaw:wp_pistol;objects[2].type=MT_TROOP;objects[2].x=-128*FRACUNIT;objects[3].type=MT_TROOP;objects[3].y=128*FRACUNIT;objects[4].type=MT_VILE;objects[4].x=128*FRACUNIT;objects[4].y=128*FRACUNIT;
		drop_count=sound_count=sound_origin=sound_id=0;M_ClearRandom();prndindex=(n*37+n/7)%256;P_DamageMobj(v,object(n/13%6-1),object(n/31%6-1),damages[n/20%7]);
		printf("%d %d %d %d %ld %d %d %d %d %d %d %d %d %d %d",n,v->flags,v->health,v->height,v->state-states,v->tics,v->threshold,v->reactiontime,v->momx,v->momy,v->momz,identity(v->target),prndindex,players[0].killcount,drop_count);
		if(drop_count)printf(" %d %d %d %d %d %d",drop.type,drop.flags,drop.x,drop.y,drop.z,drop.tics);else printf(" -1 0 0 0 0 0");printf(" %d %d %s\n",sound_count,sound_origin,sound_count?S_sfx[sound_id].name:"-");
	}
	return 0;
}
