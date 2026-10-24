// Original single-player count and departure routines with explicit input events.
#include <stdio.h>
#define TICRATE 35
#define SHOWNEXTLOCDELAY 4
typedef int boolean;
enum {false,true};enum {shareware,commercial};enum {StatCount,ShowNextLoc,NoState};enum {sfx_pistol=1,sfx_barexp,sfx_sgcock};
typedef struct {int skills,sitems,ssecret,stime;} wbplayerstruct_t;
typedef struct {int maxkills,maxitems,maxsecret,partime;} wbstartstruct_t;
static wbplayerstruct_t data[1],*plrs=data;static wbstartstruct_t info,*wbs=&info;
static int me,gamemode,state,acceleratestage,cnt,bcnt,sp_state,cnt_pause,cnt_kills[1],cnt_items[1],cnt_secret[1],cnt_time,cnt_par,sounds,done;
static boolean snl_pointeron;
static void WI_initAnimatedBack(void) {}
static void WI_updateAnimatedBack(void) {}
static void S_StartSound(void *origin,int sound) {(void)origin;sounds=sounds*10+sound;}
static void G_WorldDone(void) {done=1;}
static void WI_drawShowNextLoc(void) {}
#include "count.inc"
int main(void)
{
	int targets[]={0,1,50,100,150};
	for(int group=0;group<32;group++) {
		gamemode=group%2?commercial:shareware;info=(wbstartstruct_t){100,100,100,(group%3==0?0:30)*TICRATE};data[0]=(wbplayerstruct_t){targets[group%5],targets[group/3%5],targets[group/7%5],(group*13%181)*TICRATE};bcnt=cnt=done=sounds=0;WI_initStats();
		for(int step=0;step<1024;step++) {
			sounds=0;
			if(!done){bcnt++;acceleratestage=group%4==0?(step==45 || step==47 || step==70):group%4==1?(step==700 || step==702 || step==704):step==800;if(state==StatCount)WI_updateStats();else if(state==ShowNextLoc)WI_updateShowNextLoc();else WI_updateNoState();}
			if(state==NoState)WI_drawNoState();
			printf("%d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",group,step,state,sp_state,cnt_pause,cnt,cnt_kills[0],cnt_items[0],cnt_secret[0],cnt_time,cnt_par,done,sounds,snl_pointeron);
		}
	}
	return 0;
}
