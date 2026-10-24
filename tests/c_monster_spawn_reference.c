// Reuse the original room/collision bindings and metadata. Spawning, links,
// thinker insertion, damage/death, respawning and pain actions are actual C.
#define MONSTER_SPAWN_REFERENCE
#define main vile_fixture_main
#include "c_vile_reference.c"
#undef main
#include "z_zone.h"
#include "i_system.h"
#define SKULLSPEED (20*FRACUNIT)
#define BASETHRESHOLD 100
skill_t gameskill=sk_medium;
GameMode_t gamemode=commercial;
boolean netgame,automapactive,playeringame[MAXPLAYERS]={true,false,false,false};
player_t players[MAXPLAYERS];int consoleplayer;
thinker_t thinkercap;boolean floatok;
static mobj_t *allocated[128];static int removed[128],allocated_count;
static int effects[16],origins[16],effect_count;
static int spawn_id(mobj_t *mo){if(!mo)return 0;if(mo==&objects[0])return -1;for(int i=0;i<allocated_count;i++)if(allocated[i]==mo)return i+1;abort();}
void *Z_Malloc(int size,int tag,void *user){if(size!=sizeof(mobj_t)||tag!=PU_LEVEL||user||allocated_count>=128)abort();void *out=calloc(1,size);if(!out)abort();allocated[allocated_count]=out;removed[allocated_count++]=0;return out;}
void P_MobjThinker(mobj_t *mo){(void)mo;abort();}
void P_RemoveMobj(mobj_t *mo){P_UnsetThingPosition(mo);mo->thinker.function.acv=(actionf_v)(intptr_t)-1;removed[spawn_id(mo)-1]=1;}
void S_StartSound(void *origin,int sound){if(effect_count>=16)abort();effects[effect_count]=sound;origins[effect_count++]=spawn_id(origin);}
void P_CrossSpecialLine(int line,int side,mobj_t *mo){(void)line;(void)side;(void)mo;abort();}
void P_DropWeapon(player_t *p){(void)p;abort();}
void AM_Stop(void){abort();}
void I_Tactile(int a,int b,int c){(void)a;(void)b;(void)c;abort();}
#include "spawn-thinkers.inc"
#include "spawn-links.inc"
#include "spawn-try.inc"
#include "spawn-spawn.inc"
#include "spawn-damage.inc"
void A_Fall(mobj_t*);
#include "spawn-pain.inc"
static void reset_spawn(int n)
{
	for(int i=0;i<allocated_count;i++)free(allocated[i]);allocated_count=effect_count=0;memset(players,0,sizeof(players));init_world(n);P_InitThinkers();gameskill=sk_medium;M_ClearRandom();
}
static void emit_actor(mobj_t *mo)
{
	printf(" %d %d %d %d %d %u %d %d %d %d %d %d %ld %d %d %d %d %d %d %d %d %d",mo->type,mo->x,mo->y,mo->z,mo->flags,mo->angle,mo->momx,mo->momy,mo->momz,mo->height,mo->radius,mo->health,mo->state-states,mo->tics,spawn_id(mo->target),mo->reactiontime,mo->lastlook,mo->floorz,mo->ceilingz,!!(mo->flags&MF_AMBUSH),removed[spawn_id(mo)-1],mo->movedir);
}
static int effect_code(int sound){if(sound==sfx_telept)return 1;if(sound==sfx_sklatk)return 2;abort();}
static void nightmare_samples(void)
{
	int types[]={MT_TROOP,MT_HEAD,MT_BRUISER},starts[]={-240,-32,0,128,250};
	for(int n=0;n<1024;n++){
		reset_spawn(n);gameskill=sk_nightmare;sector.floorheight=(n/3%3-1)*32*FRACUNIT;sector.ceilingheight=sector.floorheight+(n/5%3==0?8:n/5%3==1?32:128)*FRACUNIT;
		init_object(0,MT_PLAYER,(n/7%3==0?starts[n%5]:-192)*FRACUNIT,(n/7%3==0?32:-192)*FRACUNIT);objects[0].player=&players[0];players[0].mo=&objects[0];players[0].health=100;link_thing(&objects[0]);
		mobj_t *c=P_SpawnMobj(64*FRACUNIT,-128*FRACUNIT,ONFLOORZ,types[n%3]);c->height/=4;c->health=-10;c->flags=(c->flags&~(MF_SOLID|MF_SHOOTABLE|MF_FLOAT|MF_NOGRAVITY))|MF_CORPSE|MF_DROPOFF;c->z=(n/11%2?128:-64)*FRACUNIT;if(n/13%2)c->radius=c->height=0;
		c->spawnpoint=(mapthing_t){.x=starts[n%5],.y=32,.angle=(n/17%8)*45,.options=n/19%2?MTF_AMBUSH:0};
		if(n/23%3==0)P_SpawnMobj(c->spawnpoint.x*FRACUNIT+24*FRACUNIT,32*FRACUNIT,ONFLOORZ,MT_BARREL);
		int before=allocated_count;prndindex=n%256;P_NightmareRespawn(c);
		printf("%d %d %d %d",n,removed[0],prndindex,allocated_count-before);for(int i=before;i<allocated_count;i++)emit_actor(allocated[i]);printf(" %d",effect_count);for(int i=0;i<effect_count;i++)printf(" %d %d",effect_code(effects[i]),origins[i]);putchar('\n');
	}
}
int main(int argc,char **argv)
{
	if(argc>1&&!strcmp(argv[1],"nightmare")){nightmare_samples();return 0;}
	int starts[]={-192,-64,0,128,240},counts[]={0,19,20,21},angles[]={0,1,ANG90/2,ANG90,ANG180,ANG270};
	for(int n=0;n<2048;n++){
		reset_spawn(n);sector.floorheight=(n/7%3-1)*32*FRACUNIT;sector.ceilingheight=sector.floorheight+(n/11%3==0?32:128)*FRACUNIT;
		init_object(0,MT_PLAYER,(n/13%2?160:-128)*FRACUNIT,96*FRACUNIT);objects[0].player=&players[0];players[0].mo=&objects[0];players[0].health=objects[0].health=n/17%3?100:0;
		if(!objects[0].health){objects[0].flags&=~(MF_SOLID|MF_SHOOTABLE);objects[0].height/=4;}if(n/19%2)objects[0].flags|=MF_SHADOW;link_thing(&objects[0]);
		mobj_t *a=P_SpawnMobj(starts[n%5]*FRACUNIT,32*FRACUNIT,ONFLOORZ,MT_PAIN);a->z=(n/23%4-1)*8*FRACUNIT;a->angle=angles[n/5%6];a->target=n/29%4?&objects[0]:NULL;if(n/31%2)a->radius=0;
		for(int i=0;i<counts[n/37%4];i++)P_SpawnMobj(-192*FRACUNIT,-128*FRACUNIT,ONFLOORZ,MT_SKULL);
		int before=allocated_count;prndindex=n%256;int action=n/41%3;if(action==0)A_PainShootSkull(a,a->angle);else if(action==1)A_PainAttack(a);else A_PainDie(a);
		printf("%d %u %d %d %d",n,a->angle,a->flags,prndindex,allocated_count-before);for(int i=before;i<allocated_count;i++)emit_actor(allocated[i]);printf(" %d",effect_count);for(int i=0;i<effect_count;i++)printf(" %d %d",effect_code(effects[i]),origins[i]);putchar('\n');
	}
	return 0;
}
