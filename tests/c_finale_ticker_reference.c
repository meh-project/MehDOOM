// Original finale ticker/responder and cast routines, with real actor metadata.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "p_local.h"
#include "doomstat.h"
#include "d_event.h"
#include "d_englsh.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/doom/sounds.c"
#include "vile-info.inc"
#include "vile-states.inc"
#define TEXTSPEED 3
#define TEXTWAIT 250
enum { F_STAGE_TEXT, F_STAGE_ARTSCREEN, F_STAGE_CAST };
GameMode_t gamemode;
int gameepisode, gamemap;
gamestate_t wipegamestate;
gameaction_t gameaction;
player_t players[MAXPLAYERS];
static unsigned int finalecount;
static const char *finaletext;
static int finalestage,castnum,casttics,castframes,castonmelee;
static boolean castdeath,castattacking;
static state_t *caststate;
static int sound_count,sound_ids[2],music;
void S_StartSound(void *origin,int sound) { if(origin || sound_count>=2)abort();sound_ids[sound_count++]=sound; }
void S_ChangeMusic(int value,int looping) { if(!looping)abort();music=value; }
void S_StartMusic(int value) { music=value; }
#include "finale-ticker.inc"
int main(void)
{
	const char *texts[] = { "STORY", "A LONGER STORY\nWITH ANOTHER LINE", "A\nB" };
	for (int group=0;group<32;group++) {
		gamemode=group%3==0?retail:commercial;gameepisode=1+group%4;gamemap=group%3==1?6:30;
		finaletext=texts[group%3];finalestage=F_STAGE_TEXT;finalecount=group%4==0?0:group%4==1?49:group%4==2?50:51;
		gameaction=ga_nothing;music=gamemode==commercial?mus_read_m:mus_victor;castnum=casttics=castframes=castonmelee=castdeath=castattacking=0;caststate=NULL;
		for (int step=0;step<512;step++) {
			int buttons=group%4==0?1:group%4==1?(step==0 || step==1 || step==2 || step==3):group%4==2?(step==200):(step%17==9);
			int event=step%19==7?1:step%23==11?2:0,handled=0;sound_count=0;wipegamestate=0;
			if(gameaction!=ga_worlddone) {
				if(event) { event_t ev={0};ev.type=event==1?ev_keydown:ev_keyup;handled=F_Responder(&ev); }
				players[0].cmd.buttons=buttons?1:0;F_Ticker();
			}
			printf("%d %d %d %u %d %d %d %ld %d %d %d %d %d %d %d %s %s\n",group,step,finalestage,finalecount,gameaction==ga_worlddone,wipegamestate==-1,castnum,caststate?caststate-states:0,castdeath,casttics,castframes,castonmelee,castattacking,handled,sound_count,sound_count>0?S_sfx[sound_ids[0]].name:"-",sound_count>1?S_sfx[sound_ids[1]].name:"-");
		}
	}
	return 0;
}
