// Pinned sound attenuation, separation and point-angle routines, with actual tables.
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
typedef struct { fixed_t x,y; angle_t angle; } mobj_t;
static fixed_t viewx,viewy;
static int gamemap,snd_SfxVolume;
#include "angle.inc"
#include "position.inc"
int main(void)
{
	fixed_t distances[]={0,1,199*FRACUNIT,200*FRACUNIT-1,200*FRACUNIT,200*FRACUNIT+1,201*FRACUNIT,700*FRACUNIT+1,1199*FRACUNIT,1200*FRACUNIT-1,1200*FRACUNIT,1200*FRACUNIT+1,1201*FRACUNIT,2000*FRACUNIT,32*FRACUNIT,512*FRACUNIT};
	int volumes[]={0,1,14,15,16,63,101,127};
	for(int n=0;n<8192;n++) {
		mobj_t listener={-301*FRACUNIT,175*FRACUNIT,(angle_t)(n/16%16)*(ANG45/2)},source={listener.x,listener.y,0};
		fixed_t distance=distances[n%16]; int axis=n/257%8;
		fixed_t dx=axis<4?distance:distance/2,dy=axis<4?0:distance;
		if(axis&1)dx=-dx;if(axis&2)dy=-dy;
		if(axis==2 || axis==3){dy=dx;dx=0;}
		source.x+=dx;source.y+=dy;gamemap=n/4096?8:1;snd_SfxVolume=volumes[n/512%8];
		if(n%4096==4094){listener.x=listener.y=30000*FRACUNIT;source.x=source.y=-30000*FRACUNIT;}
		if(n%4096==4095){listener.x=listener.y=0;source.x=source.y=30000*FRACUNIT;}
		int volume=snd_SfxVolume,separation=128;
		int audible=S_AdjustSoundParams(&listener,&source,&volume,&separation);
		printf("%d %d %d %u %d %d %d %d %d %d %d\n",n,listener.x,listener.y,listener.angle,source.x,source.y,gamemap,snd_SfxVolume,volume,separation,audible);
	}
	return 0;
}
