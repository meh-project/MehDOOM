// Test-only oracle using the pinned random stream and light thinker functions.
#include <stdio.h>
#include "../reference/chocolate-doom/src/doom/m_random.c"
typedef struct { int lightlevel; } sector_t;
typedef struct { sector_t *sector; int count,minlight,maxlight,mintime,maxtime; } lightflash_t;
typedef struct { sector_t *sector; int count,minlight,maxlight,darktime,brighttime; } strobe_t;
typedef struct { sector_t *sector; int minlight,maxlight,direction; } glow_t;
typedef struct { sector_t *sector; int count,minlight,maxlight; } fireflicker_t;
#define GLOWSPEED 8
#include "light-reference.inc"
int main(void) {
	for (int scenario=0;scenario<6;scenario++) {
		M_ClearRandom(); int kind=scenario<4?scenario:0, minimum=scenario==4?128:32, maximum=scenario==4?128:160;
		sector_t world={maximum}; lightflash_t flash={&world,0,minimum,maximum,7,64};
		strobe_t strobe={&world,0,minimum,maximum,35,5}; glow_t glow={&world,minimum,maximum,-1}; fireflicker_t fire={&world,4,minimum+16,maximum};
		if (kind==0) flash.count=(P_Random()&64)+1; if (kind==1) strobe.count=(P_Random()&7)+1;
		for (int tick=0;tick<400;tick++) {
			if (scenario==5 && tick==40) world.lightlevel=255;
			if (kind==0) T_LightFlash(&flash); if (kind==1) T_StrobeFlash(&strobe); if (kind==2) T_Glow(&glow); if (kind==3) T_FireFlicker(&fire);
			int timer=kind==0?flash.count:kind==1?strobe.count:kind==3?fire.count:0;
			printf("%d %d %d %d %d %d\n",scenario,tick,world.lightlevel,timer,kind==2?glow.direction:0,prndindex);
		}
	}
	return 0;
}
