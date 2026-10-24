// Actual S_StartSound with a non-mutating observation after pitch calculation.
// Backend/channel stubs isolate start-time eligibility and M_Random ordering.
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "../reference/chocolate-doom/src/doom/sounds.c"
typedef struct { fixed_t x,y;angle_t angle; } mobj_t;
typedef struct { mobj_t *mo; } player_t;
typedef struct { int pitch,handle; } channel_t;
static fixed_t viewx,viewy;static int consoleplayer,gamemap,snd_SfxVolume,prepared_pitch,sample;static player_t players[1];static channel_t channels[1];
void I_Error(const char *message,...) { (void)message;abort(); }
static void S_StopSound(mobj_t *p) { (void)p; }
static int S_GetChannel(mobj_t *p,sfxinfo_t *sfx) { (void)p;(void)sfx;return sample%7==0?-1:0; }
int I_GetSfxLumpNum(sfxinfo_t *sfx) { (void)sfx;return 1; }
int I_StartSound(sfxinfo_t *sfx,int channel,int volume,int sep,int pitch) { (void)sfx;(void)channel;(void)volume;(void)sep;(void)pitch;return 1; }
#include "angle.inc"
#include "position.inc"
#include "start.inc"
int main(void)
{
	int volumes[]={0,1,15,63,101,127},distances[]={0,199,200,700,1199,1200,1201,2000};
	for(sample=0;sample<16384;sample++) {
		int id=sample%108+1,kind=sample/108%3;gamemap=sample/509%2?8:1;snd_SfxVolume=volumes[sample/37%6];mobj_t listener={-128*FRACUNIT,64*FRACUNIT,(angle_t)(sample%16)*(ANG45/2)},source={listener.x+distances[sample/53%8]*FRACUNIT,listener.y,0};players[0].mo=&listener;
		M_ClearRandom();rndindex=(sample*37+sample/7)%256;prepared_pitch=0;S_StartSound(kind==0?NULL:kind==1?&listener:&source,id);
		printf("%d %s %d %d %d %d %u %d %d %d %d\n",sample,S_sfx[id].name,kind,gamemap,snd_SfxVolume,source.x,listener.angle,source.y,(sample*37+sample/7)%256,prepared_pitch,rndindex);
	}
	return 0;
}
