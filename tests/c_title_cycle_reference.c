#include <stdio.h>
#include <stdbool.h>
#include <strings.h>
#define TICRATE 35
#define DEH_String(x) (x)
enum { PST_LIVE,ga_nothing,GS_DEMOSCREEN };
enum { exe_doom_1_9,exe_ultimate,exe_final };
enum { commercial=1,bfgedition=1,mus_intro=0,mus_dm2ttl=1 };
typedef bool boolean;
static struct { int playerstate; } players[1];
static int consoleplayer,demosequence,pagetic,gameversion,gamemode,gamevariant,gameaction,gamestate;
static boolean advancedemo,usergame,paused;
static const char *pagename,*demo,*music;
static void D_AdvanceDemo(void) { advancedemo=true; }
static void G_DeferedPlayDemo(const char *name) { demo=name; }
static void S_StartMusic(int number) { music=number==mus_intro?"INTRO":"DM2TTL"; }
static int W_CheckNumForName(const char *name) { return 1; }
#include "cycle.inc"
int main(void)
{
	for(int mode=0;mode<4;mode++) {
		gameversion=mode==2?exe_ultimate:exe_doom_1_9;gamemode=mode==3?commercial:0;demosequence=-1;pagename="";
		for(int entry=0;entry<30;entry++) {
			demo="-";music="-";D_DoAdvanceDemo();int duration=0,ticks=0;
			if(demo[0]=='-'){duration=pagetic;while(!advancedemo){D_PageTicker();ticks++;}}
			printf("%d %d %s %s %s %d %d\n",mode,demosequence,demo[0]=='-'?pagename:"-",demo,music,duration,ticks);
		}
	}
	return 0;
}
