// Original animation metadata, initialisation and tick routines. Statistics and
// entering-screen transitions are selected explicitly to isolate background state.
#include <stdio.h>
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define NUMEPISODES 4
#define TICRATE 35
#define arrlen(a) (sizeof(a)/sizeof((a)[0]))
typedef struct { int unused; } patch_t;
typedef struct { int epsd,next; } wbstartstruct_t;
enum { shareware,commercial };enum { StatCount,ShowNextLoc,NoState };
static int gamemode,state,bcnt;static wbstartstruct_t info,*wbs=&info;
#include "animations.inc"
int main(void)
{
	for(int group=0;group<64;group++) {
		info.epsd=group%4;info.next=group*5/3%9;gamemode=group/4%2?commercial:shareware;state=StatCount;bcnt=0;M_ClearRandom();rndindex=group*37%256;WI_initAnimatedBack();
		for(int step=0;step<128;step++) {
			bcnt=step;if(step==47){M_Random();state=ShowNextLoc;if(gamemode!=commercial)WI_initAnimatedBack();}if(step==93){state=StatCount;WI_initAnimatedBack();}WI_updateAnimatedBack();
			int count=gamemode==commercial || info.epsd>2?0:NUMANIMS[info.epsd];printf("%d %d %d %d",group,step,rndindex,count);for(int i=0;i<10;i++){if(i<count)printf(" %d %d",anims[info.epsd][i].ctr,anims[info.epsd][i].nexttic);else printf(" -1 0");}putchar('\n');
		}
	}
	return 0;
}
