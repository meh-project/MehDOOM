/* Exercise actual pinned ammo preferences and melee actions with controlled traces. */
#include <stdio.h>
#include <string.h>
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "../reference/chocolate-doom/src/tables.h"
#define MELEERANGE (64*FRACUNIT)
#define MF_JUSTATTACKED 0x80
#define pw_strength 0
#define ps_weapon 0
#define sfx_punch 1
#define sfx_sawful 2
#define sfx_sawhit 3
typedef int ammotype_t;
enum {wp_fist,wp_pistol,wp_shotgun,wp_chaingun,wp_missile,wp_plasma,wp_bfg,wp_chainsaw,wp_supershotgun,wp_nochange};
enum {am_clip,am_shell,am_cell,am_misl,am_noammo};
enum {shareware,registered,commercial};
static int gamemode,deh_bfg_cells_per_shot=40;
typedef struct { int x,y,flags; angle_t angle; } mobj_t;
typedef struct { int readyweapon,pendingweapon,ammo[4],weaponowned[9],powers[1]; mobj_t *mo; } player_t;
typedef struct { int unused; } pspdef_t;
static struct { int ammo,downstate; } weaponinfo[9];
static int lowered,hit,sound,shotdamage,shotrange;
static angle_t desired,shotangle;
static mobj_t victim,*linetarget;
static void P_SetPsprite(player_t *p,int slot,int state) { lowered=1; }
static int P_AimLineAttack(mobj_t *mo,angle_t angle,int range) { return 0; }
static void P_LineAttack(mobj_t *mo,angle_t angle,int range,int slope,int damage) {
 shotangle=angle;shotrange=range;shotdamage=damage;linetarget=hit?&victim:NULL;
}
static void S_StartSound(mobj_t *mo,int effect) { sound=effect; }
static angle_t R_PointToAngle2(int x,int y,int tx,int ty) { return desired; }
#include "weapon-reference.inc"
int main(int argc,char **argv) {
 int ammo[]={am_noammo,am_clip,am_shell,am_clip,am_misl,am_cell,am_cell,am_noammo,am_shell};
 for(int w=0;w<9;w++) weaponinfo[w].ammo=ammo[w];
 if(!strcmp(argv[1],"ammo")) {
  int values[]={0,1,2,3,40,41};
  for(int n=0;n<4096;n++) {
   player_t p={0};p.readyweapon=(n/2)%9;p.pendingweapon=wp_nochange;gamemode=n%2?commercial:registered;lowered=0;
   for(int w=0;w<9;w++) p.weaponowned[w]=!!((n*13&511)&(1<<w));
   for(int i=0;i<4;i++) p.ammo[i]=values[(n/(i+1)+i)%6];
   int ready=P_CheckAmmo(&p);printf("%d %d %d\n",ready,p.pendingweapon==wp_nochange?0:p.pendingweapon+1,lowered);
  }
 } else {
  angle_t deltas[]={0,1,ANG90/20,ANG90/20+1,ANG180,ANG180+1,0-ANG90/20,0-ANG90/20-1,0xffffffffu};
  for(int n=0;n<4096;n++) {
   player_t p={0};mobj_t body={0};p.mo=&body;body.angle=(angle_t)n*123456789u;p.powers[0]=(n/3)%2;
   desired=body.angle+deltas[(n/7)%9];hit=(n/5)%2;sound=0;M_ClearRandom();for(int i=0;i<(n/2)%256;i++)P_Random();
   if(n%2) A_Saw(&p,NULL); else A_Punch(&p,NULL);
   printf("%d %u %d %u %d %d\n",shotdamage,shotangle,shotrange,body.angle,!!(body.flags&MF_JUSTATTACKED),prndindex);
  }
 }
}
