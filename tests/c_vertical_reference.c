/* Actual pinned vertical movement, with player/missile services excluded. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
typedef int32_t fixed_t;
#define GRAVITY 65536
#define VIEWHEIGHT (41*65536)
#define FLOATSPEED (4*65536)
#define MF_FLOAT 0x4000
#define MF_SKULLFLY 0x1000000
#define MF_INFLOAT 0x200000
#define MF_NOGRAVITY 512
#define MF_MISSILE 0x10000
#define MF_NOCLIP 0x1000
#define exe_ultimate 1
#define sfx_oof 0
static int gameversion=1;
struct player { int viewheight,deltaviewheight; };
typedef struct mobj { fixed_t x,y,z,momz,height,floorz,ceilingz; int flags; struct player *player; struct mobj *target; } mobj_t;
static void S_StartSound(void *mo,int sound) { abort(); }
static void P_ExplodeMissile(mobj_t *mo) { abort(); }
#include "distance-reference.inc"
#include "vertical-reference.inc"
int main(void) {
 int flags[]={0,512,256|512,0x4000|512,0x4000|512|MF_INFLOAT};
 for(int scenario=0;scenario<300;scenario++) {
  mobj_t target={0},mo={0}; mo.flags=flags[scenario%5]; mo.x=(scenario%9)*8*65536;
  mo.z=(scenario%7)*20*65536-16*65536; mo.momz=((scenario%11)-5)*65536;
  mo.height=(scenario%3+1)*16*65536; mo.floorz=(scenario%2)*8*65536; mo.ceilingz=(scenario%4+1)*32*65536;
  target.z=(scenario%5)*24*65536; mo.target=scenario%3?&target:NULL;
  for(int tick=0;tick<12;tick++) {
   if(mo.z!=mo.floorz || mo.momz) P_ZMovement(&mo);
   printf("%d %d\n",mo.z,mo.momz);
  }
 }
}
