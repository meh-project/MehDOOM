// Oracle using the actual pinned P_DamageMobj and point-angle routines.
// State/audio/platform stubs retain the single death-duration random draw.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MF_SHOOTABLE 4
#define MF_SKULLFLY 0x1000000
#define MF_NOCLIP 0x1000
#define MF_JUSTHIT 64
#define CF_GODMODE 2
#define BASETHRESHOLD 100
#define S_NULL 0
enum { sk_baby,sk_easy,sk_medium,sk_hard,sk_nightmare,wp_chainsaw=7,MT_VILE=3,pw_invulnerability=0,exe_doom_1_5=5 };
typedef struct { int unused; } state_t;
typedef struct { int mass,painchance,painstate,spawnstate,seestate; } mobjinfo_t;
typedef struct { int special; fixed_t floorheight; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
typedef struct mobj_s mobj_t;
typedef struct { int readyweapon,powers[2],cheats,armortype,armorpoints,health,damagecount,secretcount; mobj_t *attacker; mobj_t *mo; } player_t;
struct mobj_s {
	int flags,health,type,reactiontime,threshold; fixed_t x,y,z,momx,momy,momz;
	mobjinfo_t *info; player_t *player; subsector_t *subsector; state_t *state; mobj_t *target;
};
static state_t states[4];
static player_t players[1];
static int consoleplayer,gameskill,gameversion=5,pain;
static fixed_t viewx,viewy;
#include "damage-angle-reference.inc"
void I_Tactile(int a,int b,int c) { (void)a;(void)b;(void)c; }
static void P_SetMobjState(mobj_t *target,int state) { target->state=&states[state]; pain++; }
static void P_KillMobj(mobj_t *source,mobj_t *target) { (void)source;(void)target; P_Random(); }
#include "damage-reference.inc"
int main(void) {
	int positions[8][2]={{-128,0},{128,0},{0,128},{0,-128},{128,128},{-128,128},{128,-128},{-128,-128}};
	int damages[]={0,1,10,30,120,1000,10000},seeds[]={0,1,17,255};
	for (int mode=0;mode<11;mode++) for (int direction=0;direction<8;direction++) for (int d=0;d<7;d++) for (int r=0;r<4;r++) {
		memset(players,0,sizeof(players)); player_t *p=&players[0];
		sector_t sector={mode==5?11:0}; subsector_t sub={&sector}; mobjinfo_t info={100,255,1,0,2};
		mobj_t victim={0},inflictor={0},source={0};
		victim.flags=MF_SHOOTABLE; victim.health=mode==5?15:mode==8?10:100; victim.info=&info; victim.player=p; victim.subsector=&sub; victim.state=&states[3]; victim.reactiontime=18;
		p->health=victim.health; p->armortype=mode==2?1:mode==3?2:0; p->armorpoints=p->armortype?20:0;
		p->powers[0]=mode==4?35:0; p->readyweapon=mode==6?wp_chainsaw:1;
		victim.z=mode==8?96*FRACUNIT:0; inflictor.x=positions[direction][0]*FRACUNIT; inflictor.y=positions[direction][1]*FRACUNIT;
		source.x=192*FRACUNIT; source.y=96*FRACUNIT; if (mode==7 || mode==10) victim.flags|=MF_NOCLIP;
		if (mode==9 || mode==10) p->cheats=CF_GODMODE;
		gameskill=mode==1?sk_baby:sk_medium; M_ClearRandom(); for (int i=0;i<seeds[r];i++) P_Random(); pain=0;
		P_DamageMobj(&victim,&inflictor,mode==6?&victim:&source,damages[d]);
		printf("%d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",mode,direction,d,seeds[r],victim.momx,victim.momy,p->health,p->armorpoints,p->armortype,p->damagecount,pain,p->attacker?(mode==6?-1:2):0,victim.reactiontime,prndindex);
	}
	return 0;
}
