// Actual EV_Teleport with controlled occupancy. Telefrag callbacks and block-list
// order are covered separately; this fixture checks selection and arrival/fog.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "p_local.h"
#include "doomstat.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
GameVersion_t gameversion=exe_ultimate;
static sector_t world[2];sector_t *sectors=world;int numsectors=2;
thinker_t thinkercap;
static mobj_t destinations[4],fogs[2];static subsector_t leaves[4];
static int sample,fog_count,sound_count,sound_origins[2];
void P_MobjThinker(mobj_t *p) { (void)p;abort(); }
boolean P_TeleportMove(mobj_t *p,fixed_t x,fixed_t y) {
	if(!p->player && sample%7==0)return false;p->x=x;p->y=y;p->floorz=world[x<0?0:1].floorheight;p->ceilingz=128*FRACUNIT;return true;
}
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) {
	if(fog_count>=2 || type!=MT_TFOG)abort();mobj_t *p=&fogs[fog_count++];p->x=x;p->y=y;p->z=z;P_Random();return p;
}
void S_StartSound(void *p,int sound) { if(sound_count>=2 || sound!=sfx_telept)abort();sound_origins[sound_count++]=p==&fogs[0]?1:p==&fogs[1]?2:-99; }
#include "teleport.inc"
int main(void)
{
	int floor0[]={-128,0,24,64},floor1[]={-64,0,32,96},heights[]={-32,0,24,96};int points[4][2]={{-8,64},{8,-64},{-96,-64},{96,64}};
	for(sample=0;sample<8192;sample++) {
		world[0]=(sector_t){0};world[1]=(sector_t){0};world[0].tag=sample/19%3?42:0;world[1].tag=sample/23%4?42:0;world[0].floorheight=floor0[sample/11%4]*FRACUNIT;world[1].floorheight=floor1[sample/13%4]*FRACUNIT;
		thinkercap.next=&destinations[0].thinker;
		for(int i=0;i<4;i++){mobj_t *p=&destinations[i];memset(p,0,sizeof *p);p->type=MT_TELEPORTMAN;p->x=points[i][0]*FRACUNIT;p->y=points[i][1]*FRACUNIT;p->angle=(angle_t)((sample/(i*2+1))%8)*ANG45;p->subsector=&leaves[i];leaves[i].sector=&world[i%2];p->thinker.function.acp1=(actionf_p1)P_MobjThinker;p->thinker.next=i==3?&thinkercap:&destinations[i+1].thinker;}
		mobj_t actor={0};player_t player={0};if(sample%2==0)actor.player=&player;actor.x=-144*FRACUNIT;actor.y=96*FRACUNIT;actor.z=heights[sample/29%4]*FRACUNIT;actor.angle=ANG180+ANG90/8;actor.momx=3*FRACUNIT;actor.momy=-2*FRACUNIT;actor.momz=FRACUNIT;actor.floorz=world[0].floorheight;actor.ceilingz=128*FRACUNIT;actor.reactiontime=5;if(!actor.player && sample/3%2)actor.flags|=MF_MISSILE;player.viewheight=41*FRACUNIT;player.viewz=actor.z+player.viewheight;
		line_t line={0};line.tag=42;fog_count=sound_count=0;memset(fogs,0,sizeof fogs);memset(sound_origins,0,sizeof sound_origins);M_ClearRandom();prndindex=sample%256;int result=EV_Teleport(&line,0,&actor);
		printf("%d %d %d %d %d %u %d %d %d %d %d %d %d %d %d %d",sample,result,actor.x,actor.y,actor.z,actor.angle,actor.momx,actor.momy,actor.momz,actor.floorz,actor.ceilingz,actor.reactiontime,actor.player?player.viewz:0,fog_count,sound_count,prndindex);
		for(int i=0;i<2;i++){printf(" %d %d %d",fogs[i].x,fogs[i].y,fogs[i].z);}printf(" %d %d\n",sound_origins[0],sound_origins[1]);
	}
	return 0;
}
