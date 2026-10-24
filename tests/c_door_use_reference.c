// Actual tagged/manual door activation and key checks. Allocation is zeroed;
// the single target sector has one neighbouring ceiling at 128 map units.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "p_local.h"
#include "s_sound.h"
#include "sounds.h"
#include "d_englsh.h"
#include "z_zone.h"
#include "../reference/chocolate-doom/src/doom/sounds.c"
#define DEH_String(x) (x)
static sector_t world[2];sector_t *sectors=world;
static side_t side_data[2];side_t *sides=side_data;
static vldoor_t active,allocated;
static int allocations,sound_count,sound_id,sound_origin;
void I_Error(const char *message,...) { (void)message;abort(); }
void *Z_Malloc(int size,int tag,void *ptr) { (void)ptr;if(size!=sizeof(vldoor_t) || tag!=PU_LEVSPEC || allocations++)abort();memset(&allocated,0,sizeof allocated);return &allocated; }
void P_AddThinker(thinker_t *thinker) { if(thinker!=&allocated.thinker)abort(); }
void T_VerticalDoor(vldoor_t *door) { (void)door;abort(); }
void T_PlatRaise(plat_t *plat) { (void)plat;abort(); }
fixed_t P_FindLowestCeilingSurrounding(sector_t *sector) { if(sector!=&world[0])abort();return world[1].ceilingheight; }
int P_FindSectorFromLineTag(line_t *line,int start) { return start<0 && line->tag==7?0:-1; }
void S_StartSound(void *origin,int sound) { if(sound_count++)abort();sound_id=sound;sound_origin=origin==NULL?0:origin==&world[0].soundorg?1:-99; }
#include "use.inc"
int main(void)
{
	int specials[]={1,26,27,28,31,32,33,34,117,118,99,133,134,135,136,137},directions[]={-1,0,1,2};
	for(int n=0;n<8192;n++) {
		memset(world,0,sizeof world);memset(&active,0,sizeof active);world[0].ceilingheight=n/17%2?124*FRACUNIT:0;world[0].tag=7;world[1].ceilingheight=128*FRACUNIT;side_data[0].sector=&world[1];side_data[1].sector=&world[0];
		int mode=n/257%5,type=n/37%8;if(mode){active.sector=&world[0];active.type=(vldoor_e)type;active.direction=directions[mode-1];active.speed=(type>=5?8:2)*FRACUNIT;active.topheight=124*FRACUNIT;active.topcountdown=73;active.topwait=150;active.thinker.function.acp1=(actionf_p1)T_VerticalDoor;world[0].specialdata=&active;}
		line_t line={0};line.special=specials[n%16];line.tag=7;line.sidenum[0]=0;line.sidenum[1]=1;player_t player={0};mobj_t actor={0};actor.player=&player;
		int mask=n/16%64;for(int i=0;i<6;i++)player.cards[i]=!!(mask&(1<<i));allocations=sound_count=sound_origin=0;sound_id=sfx_None;
		if(n%16<10)EV_VerticalDoor(&line,&actor);else EV_DoLockedDoor(&line,vld_blazeOpen,&actor);
		vldoor_t *door=world[0].specialdata;int kind=0;if(door){switch(door->type){case vld_normal:case vld_blazeRaise:kind=0;break;case vld_open:case vld_blazeOpen:kind=1;break;case vld_close:case vld_blazeClose:kind=2;break;case vld_close30ThenOpen:kind=3;break;case vld_raiseIn5Mins:kind=4;break;}}
		printf("%d %d %d %d %d %d %d %d %d %d %d|%s|%s\n",n,door!=NULL,kind,door?door->direction:0,door?door->speed:0,door?door->topheight:0,door?door->topcountdown:0,allocations,n%16<10?line.special:-1,sound_count,sound_origin,sound_count?S_sfx[sound_id].name:"-",player.message?player.message:"-");
	}
	return 0;
}
