// Execute all original single-player pickup actions and grant helpers. Both
// target executable profiles use the unmodified original item messages.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "doomdef.h"
#include "info.h"
#include "d_englsh.h"
#include "../reference/chocolate-doom/src/m_fixed.h"
#define BONUSADD 6
#define MAXHEALTH 100
#define MF_DROPPED 0x20000
#define MF_SHADOW 0x40000
#define MF_COUNTITEM 0x800000
#define DEH_String(x) (x)
enum { sfx_itemup=1,sfx_wpnup,sfx_getpow };
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *mo; int health,armorpoints,armortype,bonuscount,itemcount,ammo[4],maxammo[4],powers[6],weaponowned[9],cards[6],backpack,readyweapon,pendingweapon; const char *message; } player_t;
struct mobj_s { fixed_t z,height; int flags,health,sprite,removed; player_t *player; };
static player_t players[1];static int gameskill,gamemode,gameversion,netgame,deathmatch,consoleplayer,sound;
static int deh_green_armor_class=1,deh_blue_armor_class=2,deh_max_health=200,deh_max_armor=200,deh_soulsphere_health=100,deh_max_soulsphere=200,deh_megasphere_health=200;
static struct { int ammo; } weaponinfo[9]={{am_noammo},{am_clip},{am_shell},{am_clip},{am_misl},{am_cell},{am_cell},{am_noammo},{am_shell}};
static void P_RemoveMobj(mobj_t *mo){mo->removed=1;}
static void S_StartSound(void *origin,int effect){(void)origin;sound=effect;}
void I_Error(const char *message,...){(void)message;abort();}
#include "pickup-reference.inc"
int main(void)
{
	int sprites[]={SPR_ARM1,SPR_ARM2,SPR_BON1,SPR_BON2,SPR_SOUL,SPR_MEGA,SPR_BKEY,SPR_YKEY,SPR_RKEY,SPR_BSKU,SPR_YSKU,SPR_RSKU,SPR_STIM,SPR_MEDI,SPR_PINV,SPR_PSTR,SPR_PINS,SPR_SUIT,SPR_PMAP,SPR_PVIS,SPR_CLIP,SPR_AMMO,SPR_ROCK,SPR_BROK,SPR_CELL,SPR_CELP,SPR_SHEL,SPR_SBOX,SPR_BPAK,SPR_BFUG,SPR_MGUN,SPR_CSAW,SPR_LAUN,SPR_PLAS,SPR_SHOT,SPR_SGN2};
	int healths[]={1,24,25,50,99,100,199,200},armors[]={0,50,99,100,199,200},caps[]={200,50,300,50},timers[]={0,1,123,9999};const char *previous="PREVIOUS MESSAGE";
	for(int n=0;n<11520;n++){
		int variant=n%32,item=n/32%36;gameskill=n/(32*36)%5;gamemode=n/(32*36*5)%2?commercial:retail;gameversion=gamemode==commercial?exe_doom_1_9:exe_ultimate;
		memset(players,0,sizeof(players));player_t *p=&players[0];mobj_t body={0},special={0};p->mo=&body;body.player=p;body.height=56*FRACUNIT;
		body.health=p->health=healths[variant%8];p->armorpoints=armors[variant/2%6];p->armortype=variant/3%3;p->readyweapon=variant%9;p->pendingweapon=variant%4?((variant+2)%9):wp_nochange;
		p->backpack=variant/5%2;p->bonuscount=variant*7;p->itemcount=variant/4;p->message=previous;
		for(int i=0;i<9;i++)p->weaponowned[i]=!!((variant*73&511)&(1<<i));p->weaponowned[0]=p->weaponowned[1]=p->weaponowned[p->readyweapon]=1;
		for(int i=0;i<4;i++){p->maxammo[i]=caps[i]*(p->backpack?2:1);int values[]={0,1,p->maxammo[i]-1,p->maxammo[i]};p->ammo[i]=values[variant/(i+1)%4];}
		for(int i=0;i<6;i++){p->cards[i]=!!((variant*11&63)&(1<<i));p->powers[i]=timers[(variant+i)/3%4];}p->powers[pw_allmap]=variant&1;
		special.sprite=sprites[item];special.flags=(variant&1?MF_DROPPED:0)|(variant/2%2?MF_COUNTITEM:0);sound=0;
		P_TouchSpecialThing(&special,&body);
		printf("%d %d %d %d %d %d %d %d %d",n,special.removed,p->health,p->armorpoints,p->armortype,p->pendingweapon==wp_nochange?0:p->pendingweapon+1,p->bonuscount,p->itemcount,p->backpack);
		for(int i=0;i<9;i++)printf(" %d",p->weaponowned[i]);for(int i=0;i<4;i++)printf(" %d",p->ammo[i]);for(int i=0;i<4;i++)printf(" %d",p->maxammo[i]);for(int i=0;i<6;i++)printf(" %d",p->cards[i]);for(int i=0;i<6;i++)printf(" %d",p->powers[i]);
		printf(" %d %d\t",sound,p->message!=previous);for(const char *at=p->message;*at;at++)putchar(toupper((unsigned char)*at));putchar('\n');
	}
	return 0;
}
