/* Actual door/plane routines with one height-clipped obstruction. The fixture
 * toggles shootability to control blocking without introducing damage randomness. */
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#define FRACUNIT 65536
#define TICRATE 35
typedef int boolean;
typedef int32_t fixed_t;
typedef enum { ok,crushed,pastdest } result_e;
typedef struct { fixed_t floorheight,ceilingheight;int soundorg;void *specialdata; } sector_t;
typedef struct { fixed_t x,y,z,floorz,ceilingz,height; } mobj_t;
typedef enum { vld_normal,vld_open,vld_close,vld_close30ThenOpen,vld_raiseIn5Mins,vld_blazeRaise,vld_blazeOpen,vld_blazeClose } vldoor_e;
typedef struct { int thinker;sector_t *sector;vldoor_e type;fixed_t speed,topheight;int direction,topcountdown,topwait; } vldoor_t;
enum {sfx_doropn=1,sfx_dorcls,sfx_bdopn,sfx_bdcls};
static sector_t world;static mobj_t rider;static fixed_t tmfloorz,tmceilingz;static int blocked,removed,soundcode;
static void S_StartSound(void *origin,int sound) { soundcode=soundcode*10+sound; }
static void P_RemoveThinker(void *thinker) { removed=1; }
static boolean P_CheckPosition(mobj_t *thing,fixed_t x,fixed_t y) { tmfloorz=world.floorheight;tmceilingz=world.ceilingheight;return true; }
#include "height-reference.inc"
static boolean P_ChangeSector(sector_t *sector,boolean crush) { boolean fits=P_ThingHeightClip(&rider);return !fits && blocked; }
#include "plane-reference.inc"
#include "door-reference.inc"
int main(void) {
 for(int type=0;type<8;type++) {
  int closing=type==2||type==3||type==7;world=(sector_t){0,closing?128*FRACUNIT:0,0,NULL};rider=(mobj_t){0,0,0,0,world.ceilingheight,56*FRACUNIT};removed=0;
  vldoor_t door={0,&world,(vldoor_e)type,type>=5?8*FRACUNIT:2*FRACUNIT,(type==3?128:124)*FRACUNIT,closing?-1:1,0,150};
  if(type==4){door.direction=2;door.topcountdown=3;}world.specialdata=&door;
  for(int tick=0;tick<1300;tick++) {
   blocked=(tick/41+type)%3!=0;soundcode=0;if(!removed)T_VerticalDoor(&door);
   int kind=door.type;if(kind>=5)kind=kind==5?0:kind==6?1:2;
   printf("%d %d %d %d %d %d %d %d %d\n",type,tick,world.ceilingheight,rider.z,door.direction,door.topcountdown,kind,removed,soundcode);
  }
 }
}
