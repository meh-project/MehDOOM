// Original per-frame sound update and channel stop routines. The backend tracks
// parameters and simulated completion; moving actors keep stable addresses.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
typedef struct { fixed_t x,y; angle_t angle; } mobj_t;
typedef struct sfxinfo_s { struct sfxinfo_s *link; int volume,usefulness; } sfxinfo_t;
typedef struct { sfxinfo_t *sfxinfo; mobj_t *origin; int handle; } channel_t;
static fixed_t viewx,viewy;
static int gamemap,snd_SfxVolume,snd_channels=8;
static channel_t channels[8];
static int playing[8],volumes[8],separations[8];
static void I_UpdateSound(void) {}
static int I_SoundIsPlaying(int handle) { return playing[handle]; }
static void I_StopSound(int handle) { playing[handle]=0; }
static void I_UpdateSoundParams(int handle,int volume,int separation) { volumes[handle]=volume;separations[handle]=separation; }
#include "angle.inc"
#include "position.inc"
#include "updates.inc"
int main(void)
{
	mobj_t listener,actors[4],sectors[2]={{200*FRACUNIT,500*FRACUNIT,0},{100*FRACUNIT,-100*FRACUNIT,0}};
	int settings[]={0,1,3,5,8,10}; sfxinfo_t sound={NULL,0,100000};
	for(int group=0;group<32;group++) {
		memset(channels,0,sizeof channels);memset(actors,0,sizeof actors);int removed[4]={0};
		mobj_t *origins[]={NULL,&listener,&actors[0],&actors[1],&sectors[0],&actors[2],&actors[3],&sectors[1]};
		for(int i=0;i<8;i++){channels[i]=(channel_t){&sound,origins[i],i};playing[i]=1;volumes[i]=64;separations[i]=160;}
		for(int tick=0;tick<16;tick++) {
			gamemap=group%2?8:1;int setting=settings[(group+tick/4)%6];snd_SfxVolume=setting*127/10;
			listener=(mobj_t){(group*17+tick*23-400)*FRACUNIT,(group*13-tick*11-200)*FRACUNIT,(angle_t)(group+tick)*(ANG45/2)};
			for(int i=0;i<4;i++){actors[i].x=((group*37+tick*53+i*311)%3000-1500)*FRACUNIT+tick;actors[i].y=((group*71-tick*19+i*257)%2000-1000)*FRACUNIT;}
			int finished=tick==5?1<<((group+2)%8):tick==12?1<<((group+5)%8):0;
			for(int i=0;i<8;i++)if(finished&(1<<i))playing[i]=0;
			if(tick==9){int id=group%4;removed[id]=1;S_StopSound(&actors[id]);}
			S_UpdateSounds(&listener);
			printf("%d %d %d %d %d %d %u %d",group,tick,gamemap,setting,listener.x,listener.y,listener.angle,finished);
			for(int i=0;i<4;i++)printf(" %d %d %d",actors[i].x,actors[i].y,removed[i]);
			for(int i=0;i<8;i++)printf(" %d %d %d",channels[i].sfxinfo!=NULL,volumes[i],separations[i]);putchar('\n');
		}
	}
	return 0;
}
