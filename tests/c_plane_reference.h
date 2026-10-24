// Shared test-only world for the pinned plane, platform and ceiling routines.
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#define FRACUNIT 65536
#define false 0
#define true 1
typedef int boolean;
typedef int32_t fixed_t;
typedef enum { ok, crushed, pastdest } result_e;
typedef struct { fixed_t floorheight, ceilingheight; int soundorg; } sector_t;
typedef struct { fixed_t x,y,z,floorz,ceilingz,height; } mobj_t;
static sector_t world;
static mobj_t rider;
static fixed_t tmfloorz,tmceilingz;
static int leveltime, removed;
enum { sfx_stnmov, sfx_pstart, sfx_pstop };
static void S_StartSound(void *origin,int sound) { (void)origin; (void)sound; }
static boolean P_CheckPosition(mobj_t *thing,fixed_t x,fixed_t y) {
	(void)thing; (void)x; (void)y; tmfloorz=world.floorheight; tmceilingz=world.ceilingheight; return true;
}
#include "height-reference.inc"
static boolean P_ChangeSector(sector_t *sector,boolean crush) {
	(void)sector; (void)crush; return !P_ThingHeightClip(&rider);
}
#include "plane-reference.inc"
