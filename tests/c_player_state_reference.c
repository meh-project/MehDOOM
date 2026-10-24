// Original body/psprite thinkers, damage, death, state entry and sound actions.
// Physics and live weapon firing are outside this fixture and abort if called.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "body-enum.inc"
#define MF_SOLID 2
#define MF_SHOOTABLE 4
#define MF_NOGRAVITY 512
#define MF_DROPOFF 0x400
#define MF_NOCLIP 0x1000
#define MF_FLOAT 0x4000
#define MF_DROPPED 0x20000
#define MF_CORPSE 0x100000
#define MF_COUNTKILL 0x400000
#define MF_SKULLFLY 0x1000000
#define MF_JUSTHIT 64
#define CF_GODMODE 2
#define BASETHRESHOLD 100
#define MOBJ_CYCLE_LIMIT 1000000
#define TICRATE 35
#define WEAPONBOTTOM (128 * FRACUNIT)
#define LOWERSPEED (6 * FRACUNIT)
#define ONFLOORZ (-2147483647-1)
enum { MT_PLAYER, MT_SKULL, MT_VILE, MT_WOLFSS, MT_POSSESSED, MT_SHOTGUY, MT_CHAINGUY, MT_CLIP, MT_SHOTGUN, MT_CHAINGUN };
typedef int mobjtype_t;
typedef int statenum_t;
enum { PST_LIVE, PST_DEAD, ps_weapon=0, ps_flash=1, NUMPSPRITES=2, wp_pistol=1, wp_chainsaw=7, pw_invulnerability=0 };
enum { sk_baby, sk_easy, sk_medium, commercial=2, exe_doom_1_5=5, exe_chex=6 };
enum { sfx_None, sfx_plpain, sfx_pldeth, sfx_pdiehi, sfx_slop };
typedef struct mobj_s mobj_t;
typedef struct player_s player_t;
typedef struct psp_s pspdef_t;
typedef void (*actionf_v)(void);
typedef union { actionf_v acv; void (*acp1)(mobj_t*); void (*acp2)(player_t*,pspdef_t*); } action_t;
typedef struct { int tics,sprite,frame,nextstate,misc1,misc2; action_t action; } state_t;
typedef struct { int mass,painchance,painstate,spawnstate,seestate,spawnhealth,deathstate,xdeathstate,painsound; } mobjinfo_t;
typedef struct { int special; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
struct psp_s { state_t *state; int tics; fixed_t sx,sy; };
struct player_s { mobj_t *mo,*attacker; int health,armortype,armorpoints,powers[1],cheats,damagecount,readyweapon,pendingweapon,playerstate,killcount,frags[1]; pspdef_t psprites[2]; };
struct mobj_s {
	fixed_t x,y,z,floorz,ceilingz,momx,momy,momz,height,radius; int health,flags,type,tics,sprite,frame,reactiontime,threshold,movecount;
	mobjinfo_t *info; player_t *player; subsector_t *subsector; state_t *state; mobj_t *target; struct { action_t function; } thinker;
};
static player_t players[1];
static struct { int downstate; } weaponinfo[9];
static int gameskill=sk_medium,gamemode,gameversion=exe_doom_1_5,consoleplayer,netgame,automapactive,respawnmonsters,leveltime,sound;
static void A_PlayerScream(mobj_t*);
static void A_XScream(mobj_t*);
static void A_Pain(mobj_t*);
static void A_Fall(mobj_t*);
static void A_Lower(player_t*,pspdef_t*);
static void A_WeaponReady(player_t *p,pspdef_t *s) { (void)p; (void)s; abort(); }
#include "body-table.inc"
void I_Error(const char *message, ...) { (void)message; abort(); }
static void P_RemoveMobj(mobj_t *mo) { (void)mo; abort(); }
static void P_XYMovement(mobj_t *mo) { (void)mo; abort(); }
static void P_ZMovement(mobj_t *mo) { (void)mo; abort(); }
static void P_NightmareRespawn(mobj_t *mo) { (void)mo; abort(); }
static mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,int type) { (void)x; (void)y; (void)z; (void)type; abort(); }
static void AM_Stop(void) { automapactive=0; }
static void P_BringUpWeapon(player_t *p) { (void)p; abort(); }
static void S_StartSound(mobj_t *mo,int effect) { (void)mo; sound=effect; }
static angle_t R_PointToAngle2(fixed_t x,fixed_t y,fixed_t tx,fixed_t ty) { (void)x; (void)y; (void)tx; (void)ty; abort(); }
void I_Tactile(int a,int b,int c) { (void)a; (void)b; (void)c; }
static boolean P_SetMobjState(mobj_t*,statenum_t);
static void P_SetPsprite(player_t*,int,statenum_t);
static void P_DropWeapon(player_t*);
#include "body-actions.inc"
#include "body-mobj.inc"
#include "body-weapon.inc"
#include "body-damage.inc"

static void emit(int game,int scenario,int seed,int tick,mobj_t *mo)
{
	player_t *p=mo->player; pspdef_t *ps=&p->psprites[0];
	printf("%d %d %d %d %ld %d %d %d %d %d %d %ld %d %d\n",game,scenario,seed,tick,mo->state-states,mo->tics,mo->health,p->health,sound,prndindex,ps->sy,ps->state-states,ps->tics,p->playerstate);
}

int main(void)
{
	int damages[]={0,1,10,99,100,130,150,151,180,200,201,10000,10,180};
	int fail=0; for(int i=0;i<256;i++) if(rndtable[(i+1)&255]==255) fail=i;
	int seeds[]={0,1,3,6,255,fail};
	for(int game=0;game<2;game++) for(int scenario=0;scenario<14;scenario++) for(int r=0;r<6;r++) {
		memset(players,0,sizeof(players)); player_t *p=&players[0]; sector_t sector={0}; subsector_t sub={&sector};
		mobjinfo_t info={100,255,S_PLAY_PAIN,S_PLAY,S_PLAY_RUN1,100,S_PLAY_DIE1,S_PLAY_XDIE1,sfx_plpain};
		mobj_t mo={0}; mo.info=&info; mo.player=p; mo.subsector=&sub; mo.flags=MF_SOLID|MF_SHOOTABLE|MF_DROPOFF; mo.height=56*FRACUNIT; mo.radius=16*FRACUNIT; mo.health=100;
		p->mo=&mo; p->health=100; p->readyweapon=wp_pistol; p->psprites[0].state=&states[S_PISTOL]; p->psprites[0].tics=1; p->psprites[0].sy=32*FRACUNIT;
		weaponinfo[wp_pistol].downstate=S_PISTOLDOWN; P_SetMobjState(&mo,S_PLAY); gamemode=game?commercial:0; M_ClearRandom(); prndindex=seeds[r]; sound=0;
		P_DamageMobj(&mo,NULL,NULL,damages[scenario]); emit(game,scenario,seeds[r],-1,&mo);
		for(int tick=0;tick<80;tick++) {
			sound=0; leveltime=tick;
			if(scenario==12 && (tick==2 || tick==4 || tick==6)) P_DamageMobj(&mo,NULL,NULL,10);
			if(scenario==13 && tick==1) mo.health=p->health=100;
			if(p->playerstate==PST_DEAD) P_MovePsprites(p);
			P_MobjThinker(&mo); emit(game,scenario,seeds[r],tick,&mo);
		}
	}
	return 0;
}
