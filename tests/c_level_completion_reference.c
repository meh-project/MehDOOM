// Actual G_PlayerFinishLevel with varied inventory, lighting and counters.
#include <stdio.h>
#include <string.h>
#include "doom/doomdef.h"
#define MF_SHADOW 0x40000
typedef struct { int flags; } mobj_t;
typedef struct {
	int health,armorpoints,armortype,ammo[NUMAMMO],maxammo[NUMAMMO],weaponowned[NUMWEAPONS],cards[NUMCARDS],powers[NUMPOWERS];
	int readyweapon,pendingweapon,backpack,bonuscount,damagecount,killcount,itemcount,secretcount,extralight,fixedcolormap,cheats;
	mobj_t *mo;
} player_t;
static player_t players[1];
#include "completion.inc"
int main(void)
{
	for(int sample=0;sample<512;sample++) {
		player_t *p=&players[0];mobj_t body={6|MF_SHADOW};memset(p,0,sizeof(*p));p->mo=&body;
		p->health=sample%201;p->armorpoints=sample*3%201;p->armortype=sample%3;p->readyweapon=sample%9;p->pendingweapon=sample%10;if(p->pendingweapon==9)p->pendingweapon=wp_nochange;
		p->backpack=sample%2;p->bonuscount=sample%100;p->damagecount=sample*7%100;p->killcount=sample;p->itemcount=sample/2;p->secretcount=sample/7;p->cheats=sample%8;
		p->extralight=sample%3;p->fixedcolormap=sample%33;
		for(int i=0;i<NUMAMMO;i++){p->maxammo[i]=(i+1)*100*(1+p->backpack);p->ammo[i]=(sample*11+i)%p->maxammo[i];}
		for(int i=0;i<NUMWEAPONS;i++)p->weaponowned[i]=(sample>>i)&1;p->weaponowned[p->readyweapon]=1;
		for(int i=0;i<NUMCARDS;i++)p->cards[i]=(sample>>i)&1;
		for(int i=0;i<NUMPOWERS;i++)p->powers[i]=(sample*(i+3))%2000;p->powers[pw_allmap]=sample%2;
		G_PlayerFinishLevel(0);
		printf("%d %d %d %d %d %d %d %d %d %d %d %d %d %d %d",sample,p->health,p->armorpoints,p->armortype,p->readyweapon+1,p->pendingweapon==wp_nochange?0:p->pendingweapon+1,p->backpack,p->bonuscount,p->damagecount,p->killcount,p->itemcount,p->secretcount,p->extralight,p->fixedcolormap,p->cheats);
		for(int i=0;i<NUMAMMO;i++)printf(" %d %d",p->ammo[i],p->maxammo[i]);
		for(int i=0;i<NUMWEAPONS;i++)printf(" %d",p->weaponowned[i]);for(int i=0;i<NUMCARDS;i++)printf(" %d",p->cards[i]);for(int i=0;i<NUMPOWERS;i++)printf(" %d",p->powers[i]);
		printf(" %d\n",(body.flags&MF_SHADOW)!=0);
	}
	return 0;
}
