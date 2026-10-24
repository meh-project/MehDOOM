// Original psprite position actions and state entry. Attacks have sufficient
// ammunition; damage/projectile actions are omitted because they do not set pose.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "pose-enum.inc"
#define WEAPONTOP (32*FRACUNIT)
#define WEAPONBOTTOM (128*FRACUNIT)
#define LOWERSPEED (6*FRACUNIT)
#define RAISESPEED (6*FRACUNIT)
#define BT_ATTACK 1
enum { PST_LIVE,PST_DEAD,ps_weapon=0,ps_flash=1,NUMPSPRITES=2 };
enum { wp_fist,wp_pistol,wp_shotgun,wp_chaingun,wp_missile,wp_plasma,wp_bfg,wp_chainsaw,wp_supershotgun,wp_nochange };
enum { sfx_sawidl,sfx_sawup };
typedef int statenum_t;
typedef struct player_s player_t;
typedef struct psp_s pspdef_t;
typedef struct { int tics,nextstate,misc1,misc2; union { void (*acp2)(player_t*,pspdef_t*); } action; } state_t;
typedef struct { state_t *state; } mobj_t;
struct psp_s { state_t *state; int tics; fixed_t sx,sy; };
struct player_s { mobj_t *mo; fixed_t bob; int readyweapon,pendingweapon,health,playerstate,attackdown; struct { int buttons; } cmd; pspdef_t psprites[2]; };
static struct { int upstate,downstate,readystate,atkstate; } weaponinfo[]={
	{S_PUNCHUP,S_PUNCHDOWN,S_PUNCH,S_PUNCH1},{S_PISTOLUP,S_PISTOLDOWN,S_PISTOL,S_PISTOL1},
	{S_SGUNUP,S_SGUNDOWN,S_SGUN,S_SGUN1},{S_CHAINUP,S_CHAINDOWN,S_CHAIN,S_CHAIN1},
	{S_MISSILEUP,S_MISSILEDOWN,S_MISSILE,S_MISSILE1},{S_PLASMAUP,S_PLASMADOWN,S_PLASMA,S_PLASMA1},
	{S_BFGUP,S_BFGDOWN,S_BFG,S_BFG1},{S_SAWUP,S_SAWDOWN,S_SAW,S_SAW1},{S_DSGUNUP,S_DSGUNDOWN,S_DSGUN,S_DSGUN1}};
static int leveltime;
static int startup_sounds;
static void A_WeaponReady(player_t*,pspdef_t*);
static void A_Lower(player_t*,pspdef_t*);
static void A_Raise(player_t*,pspdef_t*);
static void P_SetPsprite(player_t*,int,statenum_t);
#include "pose-table.inc"
static void P_SetMobjState(mobj_t *mo,int state) { mo->state=&states[state]; }
static boolean P_CheckAmmo(player_t *p) { (void)p; return true; }
static void P_NoiseAlert(mobj_t *a,mobj_t *b) { (void)a; (void)b; }
static void S_StartSound(mobj_t *mo,int sound) { (void)mo; if(sound==sfx_sawup)startup_sounds++; }
#include "pose-reference.inc"
static void setup_samples(void)
{
	for(int weapon=0;weapon<9;weapon++)for(int origin=0;origin<3;origin++)for(int mode=0;mode<4;mode++) {
		mobj_t mo={.state=&states[S_PLAY]};player_t p={0};p.mo=&mo;p.readyweapon=weapon;p.pendingweapon=wp_nochange;p.health=100;p.bob=4*FRACUNIT;p.attackdown=mode==1;
		p.psprites[0].sx=(origin-1)*7*FRACUNIT;p.psprites[1].state=&states[S_PISTOLFLASH];startup_sounds=0;leveltime=0;
		P_SetupPsprites(&p);
		for(int tick=0;tick<17;tick++) {
			if(tick){leveltime=tick-1;p.cmd.buttons=(mode==1 || (mode==2 && tick==14) || (mode==3 && tick==16))?BT_ATTACK:0;P_MovePsprites(&p);}
			pspdef_t *ps=&p.psprites[0];
			printf("%d %d %d %d %d %d %ld %d %d %d\n",weapon+1,origin,mode,tick,ps->sx,ps->sy,ps->state-states,ps->tics,p.attackdown,startup_sounds);
		}
	}
}
int main(int argc,char **argv)
{
	if(argc>1 && !strcmp(argv[1],"setup")){setup_samples();return 0;}
	fixed_t bobs[]={0,1,FRACUNIT/4,4*FRACUNIT,16*FRACUNIT,-16*FRACUNIT};
	fixed_t heights[]={32*FRACUNIT,47*FRACUNIT+1,96*FRACUNIT,127*FRACUNIT,140*FRACUNIT};
	for(int n=0;n<8192;n++) {
		mobj_t mo={.state=&states[S_PLAY_ATK1]}; player_t p={0}; p.mo=&mo; p.readyweapon=(n/3)%9;p.pendingweapon=wp_nochange;p.health=100;p.bob=bobs[(n/7)%6];leveltime=n*17;
		int branch=(n/27)%6,action=n%3; if(branch==1||branch==2)p.cmd.buttons=BT_ATTACK;if(branch==2||branch==5)p.attackdown=true;
		if(branch==3)p.pendingweapon=(p.readyweapon+1)%9;if(branch==4){p.health=0;p.playerstate=PST_DEAD;}
		if(action==1 && p.pendingweapon==wp_nochange && p.health)p.pendingweapon=p.readyweapon;
		pspdef_t *ps=&p.psprites[0];ps->sx=((n%7)-3)*FRACUNIT+13;ps->sy=heights[(n/5)%5];
		ps->state=&states[action==0?weaponinfo[p.readyweapon].readystate:action==1?weaponinfo[p.readyweapon].downstate:weaponinfo[p.readyweapon].upstate];ps->tics=1;
		if(action==0)A_WeaponReady(&p,ps);else if(action==1)A_Lower(&p,ps);else A_Raise(&p,ps);
		printf("%d %d %d %d %d %d %ld %d\n",n,ps->sx,ps->sy,p.readyweapon+1,p.pendingweapon==wp_nochange?0:p.pendingweapon+1,p.attackdown,ps->state?ps->state-states:0,ps->tics);
	}
	return 0;
}
