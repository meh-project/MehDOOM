// Actual Ultimate/Doom II boss decisions and Keen death actions. World services
// record the requested floor/door action and tag; non-mobj thinkers are ignored.
#include <stdio.h>
#include <stdlib.h>
#include "p_local.h"
#include "doomstat.h"
GameMode_t gamemode;
GameVersion_t gameversion=exe_ultimate;
int gameepisode,gamemap;
player_t players[MAXPLAYERS];boolean playeringame[MAXPLAYERS]={true,false,false,false};
thinker_t thinkercap;
static int action,tag;
void P_MobjThinker(mobj_t *mo) { (void)mo;abort(); }
int EV_DoFloor(line_t *line,floor_e kind) { if(action)abort();action=kind==lowerFloorToLowest?1:kind==raiseToTexture?2:-99;tag=line->tag;return 1; }
int EV_DoDoor(line_t *line,vldoor_e kind) { if(action)abort();action=kind==vld_open?3:kind==vld_blazeOpen?4:-99;tag=line->tag;return 1; }
void G_ExitLevel(void) { if(action)abort();action=5; }
#include "boss.inc"
int main(void)
{
	int episodes[]={1,2,3,4,4,1,0,0,0,0},maps[]={8,8,8,6,8,1,7,8,32,30},types[]={MT_BRUISER,MT_CYBORG,MT_SPIDER,MT_FATSO,MT_BABY,MT_KEEN,MT_TROOP},healths[]={0,-1,100};
	for(int n=0;n<4096;n++) {
		int map=n/2%10;gameepisode=episodes[map];gamemap=maps[map];gamemode=gameepisode?retail:commercial;players[0].health=n/140%2?100:0;
		mobj_t actor={0},other={0};actor.type=types[n/20%7];actor.flags=MF_SOLID|MF_CORPSE;actor.health=-1;other.type=n/840%2?actor.type:actor.type==MT_TROOP?MT_POSSESSED:MT_TROOP;other.health=healths[n/280%3];
		thinkercap.next=&actor.thinker;actor.thinker.next=&other.thinker;other.thinker.next=&thinkercap;actor.thinker.function.acp1=(actionf_p1)P_MobjThinker;other.thinker.function.acp1=n/1680%2?NULL:(actionf_p1)P_MobjThinker;
		action=tag=0;if(n%2)A_KeenDie(&actor);else A_BossDeath(&actor);
		printf("%d %d %d %d\n",n,action,tag,actor.flags);
	}
	return 0;
}
