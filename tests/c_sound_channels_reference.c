// Actual default eight-channel allocation/replacement with controlled backend
// handles. Finished channels are retired through the original stop routine.
#include <stdio.h>
#include <string.h>
typedef struct { int id; } mobj_t;
typedef struct { int priority,usefulness; } sfxinfo_t;
typedef struct { sfxinfo_t *sfxinfo;mobj_t *origin;int handle,pitch; } channel_t;
static channel_t channels[8];static int snd_channels=8,stopped,playing;
static int I_SoundIsPlaying(int handle){(void)handle;return playing;}
static void I_StopSound(int handle){stopped|=1<<handle;}
#include "channels.inc"
int main(void)
{
	int priorities[]={32,60,64,70,78,96,100,118,119};mobj_t sources[14];sfxinfo_t sounds[9];
	for(int i=0;i<14;i++)sources[i].id=i-1;for(int i=0;i<9;i++)sounds[i]=(sfxinfo_t){priorities[i],100000};
	for(int group=0;group<256;group++){
		memset(channels,0,sizeof(channels));
		for(int tick=0;tick<32;tick++){
			int n=group*32+tick,origin=(n*17+n/7)%14-1,priority=(n*13+n/11)%9,kind=tick%13==12?2:tick%9==8?1:0;stopped=0;playing=kind!=2;
			mobj_t *source=origin==0?NULL:&sources[origin+1];int slot=-1;
			if(kind==2){int channel=(n/3)%8;S_StopChannel(channel);}
			else {S_StopSound(source);if(kind==0){slot=S_GetChannel(source,&sounds[priority]);if(slot>=0)channels[slot].handle=slot;}}
			printf("%d %d %d %d %d %d %d",n,kind,origin,priorities[priority],(n/3)%8,slot,stopped);
			for(int i=0;i<8;i++)printf(" %d %d",channels[i].sfxinfo?(channels[i].origin?channels[i].origin->id:0):-99,channels[i].sfxinfo?channels[i].sfxinfo->priority:-1);putchar('\n');
		}
	}
	return 0;
}
