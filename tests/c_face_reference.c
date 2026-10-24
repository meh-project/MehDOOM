/* Exercise the pinned status-bar functions with controlled player inputs. */
#include <stdint.h>
#include <stdio.h>
#include <stdbool.h>
typedef uint32_t angle_t;
typedef bool boolean;
#define NUMWEAPONS 9
#define ST_NUMPAINFACES 5
#define ST_FACESTRIDE 8
#define ST_DEADFACE 41
#define ST_GODFACE 40
#define ST_EVILGRINCOUNT 70
#define ST_EVILGRINOFFSET 6
#define ST_TURNCOUNT 35
#define ST_OUCHOFFSET 5
#define ST_RAMPAGEOFFSET 7
#define ST_TURNOFFSET 3
#define ST_RAMPAGEDELAY 70
#define ST_STRAIGHTFACECOUNT 17
#define ST_MUCHPAIN 20
#define ANG180 0x80000000u
#define ANG45 0x20000000u
#define CF_GODMODE 1
#define pw_invulnerability 0
struct mobj { int x,y; angle_t angle; } body,attacker;
struct player { int health,bonuscount,damagecount,weaponowned[9],attackdown,cheats,powers[1]; struct mobj *mo,*attacker; } player;
static struct player *plyr=&player;
static int st_oldhealth=-1,st_facecount,st_faceindex,st_randomnumber;
static boolean oldweaponsowned[9];
static angle_t supplied_angle;
static angle_t R_PointToAngle2(int x,int y,int ax,int ay) { return supplied_angle; }
#include "face-reference.inc"
int main(void) {
 player.mo=&body; player.health=100; player.weaponowned[0]=player.weaponowned[1]=1;
 oldweaponsowned[0]=oldweaponsowned[1]=true;
 for(int tick=0;tick<600;tick++) {
  int phase=tick%200;
  player.health=phase<120?100:phase<180?37:0;
  player.bonuscount=phase>=20&&phase<26;
  if(phase==20) player.weaponowned[2]=!player.weaponowned[2];
  player.damagecount=phase>=100&&phase<145;
  player.attackdown=phase>=25&&phase<180;
  player.powers[0]=phase>=5&&phase<15;
  player.attacker=phase%11<8?&attacker:NULL;
  body.angle=(uint32_t)tick*123456789u;
  supplied_angle=(uint32_t)tick*87654321u;
  st_randomnumber=tick*37%256;
  ST_updateFaceWidget(); st_oldhealth=player.health;
  printf("%d %d\n",st_faceindex,st_facecount);
 }
}
