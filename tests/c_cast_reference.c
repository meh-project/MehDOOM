// Actual cast order, start, ticker and input responder with original metadata.
#include <stdio.h>
#include <stdlib.h>
#include <ctype.h>
#include "p_local.h"
#include "d_event.h"
#include "d_englsh.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/doom/sounds.c"
#include "vile-info.inc"
#include "vile-states.inc"
enum { F_STAGE_CAST=2 };
static int wipegamestate,finalestage,castnum,casttics,castframes,castonmelee;
static boolean castdeath,castattacking;static state_t *caststate;
static int sound_count,sound_ids[2];
#define HU_FONTSTART 33
#define HU_FONTSIZE 63
#define SCREENWIDTH 320
#define SHORT(x) (x)
static patch_t glyphs[HU_FONTSIZE],*hu_font[HU_FONTSIZE];static int first_x;
static void V_DrawPatch(int x,int y,patch_t *patch) { (void)y;(void)patch;if(first_x<0)first_x=x; }
void S_StartSound(void *origin,int sound) { if(origin || sound_count>=2)abort();sound_ids[sound_count++]=sound; }
void S_ChangeMusic(int music,int looping) { if(music!=mus_evil || !looping)abort(); }
#include "cast.inc"
int main(int argc,char **argv)
{
	(void)argv;if(argc>1){for(int i=0;i<HU_FONTSIZE;i++){glyphs[i].width=1+(i+HU_FONTSTART)%7;hu_font[i]=&glyphs[i];}for(int i=0;castorder[i].name;i++){first_x=-1;F_CastPrint(castorder[i].name);printf("%d|%d|%s|%d\n",i,castorder[i].type,castorder[i].name,first_x);}return 0;}
	for(int group=0;group<4;group++) {
		F_StartCast();
		for(int step=0;step<8192;step++) {
			sound_count=0;int event=group==0?(step%211==100?1:0):group==1?(step%3==0?1:0):group==2?(step%97==42?1:step%19==0?2:0):(step%347==203?1:step%23==0?2:0),handled=0;
			if(event){event_t ev={0};ev.type=event==1?ev_keydown:ev_keyup;ev.data1=step%128;handled=F_CastResponder(&ev);}F_CastTicker();
			printf("%d %d %d %ld %d %d %d %d %d %d %d %s %s\n",group,step,castnum,caststate-states,castdeath,casttics,castframes,castonmelee,castattacking,handled,sound_count,sound_count>0?S_sfx[sound_ids[0]].name:"-",sound_count>1?S_sfx[sound_ids[1]].name:"-");
		}
	}
	return 0;
}
