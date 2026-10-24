// Actual XY/Z, position, line clipping, opening and explosion routines. The
// fixtures contain axis-aligned rooms and no other things or special lines.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define MAXMOVE (30*FRACUNIT)
#define STOPSPEED 0x1000
#define FRICTION 0xe800
#define GRAVITY FRACUNIT
#define FLOATSPEED (4*FRACUNIT)
#define VIEWHEIGHT (41*FRACUNIT)
#define MAPBLOCKSHIFT 23
#define MAXRADIUS (32*FRACUNIT)
#define MF_NOGRAVITY 512
#define MF_DROPOFF 0x400
#define MF_NOCLIP 0x1000
#define MF_FLOAT 0x4000
#define MF_TELEPORT 0x8000
#define MF_MISSILE 0x10000
#define MF_CORPSE 0x100000
#define MF_INFLOAT 0x200000
#define MF_SKULLFLY 0x1000000
#define CF_NOMOMENTUM 4
#define ML_BLOCKING 1
#define ML_BLOCKMONSTERS 2
#define MAXSPECIALCROSS_ORIGINAL 8
#define exe_ultimate 1
#define sfx_oof 0
enum {BOXTOP,BOXBOTTOM,BOXLEFT,BOXRIGHT,S_PLAY=0,S_PLAY_RUN1=1};
typedef struct { int unused; } state_t;
static state_t states[5];
typedef struct { fixed_t x,y; } vertex_t;
typedef struct { fixed_t floorheight,ceilingheight; int ceilingpic; } sector_t;
typedef struct { sector_t *sector; } subsector_t;
typedef struct { vertex_t *v1,*v2; fixed_t bbox[4]; int flags,special,validcount,sidenum[2]; sector_t *frontsector,*backsector; } line_t;
typedef struct { int spawnstate,deathstate,deathsound,spawntics; } mobjinfo_t;
typedef struct mobj_s mobj_t;
typedef struct { mobj_t *mo; ticcmd_t cmd; int cheats,viewheight,deltaviewheight; } player_t;
struct mobj_s { fixed_t x,y,z,momx,momy,momz,floorz,ceilingz,height,radius; int flags,tics,type,removed,phase; mobj_t *target; mobjinfo_t *info; player_t *player; state_t *state; subsector_t *subsector; };
static sector_t sectors[2]; static subsector_t subs[2]={{&sectors[0]},{&sectors[1]}};
static line_t lines[7],*ceilingline,*spechit[16]; static int numlines,validcount,numspechit,tmflags,portal,skyflatnum=1,gameversion,tries,sounds;
static fixed_t tmx,tmy,tmbbox[4],tmfloorz,tmceilingz,tmdropoffz,openrange,opentop,openbottom,lowfloor;
static fixed_t bmaporgx=-256*FRACUNIT,bmaporgy=-256*FRACUNIT; static int bmapwidth=4,bmapheight=4;
static mobj_t *tmthing; static boolean floatok; static mobjinfo_t mobjinfo[2]={{2,1,1,4},{2,1,1,10}};
static subsector_t *R_PointInSubsector(fixed_t x,fixed_t y) { (void)y; return &subs[portal && x>0]; }
static int P_BoxOnLineSide(fixed_t *box,line_t *line) { (void)box; if(line->v1->x!=line->v2->x && line->v1->y!=line->v2->y) abort(); return -1; }
static boolean PIT_CheckThing(mobj_t *thing) { (void)thing; abort(); }
static boolean P_BlockThingsIterator(int x,int y,boolean (*callback)(mobj_t*)) { (void)x;(void)y;(void)callback;return true; }
static boolean PIT_CheckLine(line_t*);
static boolean P_BlockLinesIterator(int x,int y,boolean (*callback)(line_t*)) {
	if(x<0||y<0||x>=bmapwidth||y>=bmapheight)return true;
	for(int i=0;i<numlines;i++){if(lines[i].validcount==validcount)continue;lines[i].validcount=validcount;if(!callback(&lines[i]))return false;}return true;
}
static void SpechitOverrun(line_t *line) { (void)line; abort(); }
static void P_UnsetThingPosition(mobj_t *mo) { (void)mo; }
static void P_SetThingPosition(mobj_t *mo) { mo->subsector=R_PointInSubsector(mo->x,mo->y); }
static int P_PointOnLineSide(fixed_t x,fixed_t y,line_t *line) { (void)x;(void)y;(void)line;abort(); }
static void P_CrossSpecialLine(int line,int side,mobj_t *mo) { (void)line;(void)side;(void)mo;abort(); }
static void P_SetMobjState(mobj_t *mo,int state) { mo->phase=state;mo->state=&states[state];mo->tics=state==1?6:mo->info->spawntics; }
static void P_RemoveMobj(mobj_t *mo) { mo->removed=1; }
static void P_SlideMove(mobj_t *mo) { (void)mo;abort(); }
static void S_StartSound(mobj_t *mo,int sound) { (void)mo;(void)sound;sounds++; }
#include "actor-openings.inc"
#include "actor-position.inc"
static boolean P_TryMove(mobj_t *mo,fixed_t x,fixed_t y) { tries++; return P_TryMoveReference(mo,x,y); }
#include "actor-motion.inc"

static void world(int mode)
{
	static vertex_t square[]={{-256*FRACUNIT,-256*FRACUNIT},{-256*FRACUNIT,256*FRACUNIT},{256*FRACUNIT,256*FRACUNIT},{256*FRACUNIT,-256*FRACUNIT}};
	static vertex_t split[]={{-256*FRACUNIT,-256*FRACUNIT},{-256*FRACUNIT,256*FRACUNIT},{0,256*FRACUNIT},{256*FRACUNIT,256*FRACUNIT},{256*FRACUNIT,-256*FRACUNIT},{0,-256*FRACUNIT}};
	portal=mode==7||mode==8||mode==10; sectors[0]=(sector_t){0,128*FRACUNIT,mode==7}; sectors[1]=(sector_t){mode==10?32*FRACUNIT:0,(mode==10?96:64)*FRACUNIT,mode==7};
	memset(lines,0,sizeof(lines)); numlines=portal?7:4;
	for(int i=0;i<numlines;i++){
		line_t *l=&lines[i]; l->v1=portal?&split[i%6]:&square[i];l->v2=portal?&split[(i+1)%6]:&square[(i+1)%4];l->frontsector=&sectors[portal&&i>=2&&i<=4]; l->sidenum[1]=-1;
		if(i==6){l->v1=&split[5];l->v2=&split[2];l->frontsector=&sectors[1];l->backsector=&sectors[0];l->sidenum[1]=0;l->flags=4;}
		l->bbox[BOXLEFT]=l->v1->x<l->v2->x?l->v1->x:l->v2->x;l->bbox[BOXRIGHT]=l->v1->x>l->v2->x?l->v1->x:l->v2->x;
		l->bbox[BOXBOTTOM]=l->v1->y<l->v2->y?l->v1->y:l->v2->y;l->bbox[BOXTOP]=l->v1->y>l->v2->y?l->v1->y:l->v2->y;
	}
	validcount=0;
}

int main(void)
{
	fixed_t speeds[]={-40*FRACUNIT,-16*FRACUNIT-1,-1,0,1,8*FRACUNIT,15*FRACUNIT,16*FRACUNIT+1,40*FRACUNIT};
	for(int game=0;game<2;game++)for(int mode=0;mode<13;mode++)for(int sx=0;sx<9;sx++)for(int sy=0;sy<9;sy++){
		world(mode); mobj_t mo={0};mo.info=&mobjinfo[mode==4||mode==5||mode==11||mode==12];mo.type=mo.info==&mobjinfo[1];mo.state=&states[0];mo.subsector=&subs[0];mo.height=8*FRACUNIT;mo.radius=6*FRACUNIT;mo.ceilingz=128*FRACUNIT;mo.z=32*FRACUNIT;mo.tics=8;
		mo.flags=MF_MISSILE|MF_NOGRAVITY|MF_DROPOFF|16;mo.momx=speeds[sx];mo.momy=speeds[sy];
		if(mo.type)mo.flags=MF_SKULLFLY|MF_FLOAT|MF_NOGRAVITY|6;
		if(mode==1){mo.z=16*FRACUNIT;mo.momz=-24*FRACUNIT;}if(mode==2||mode==3){mo.z=112*FRACUNIT;mo.momz=24*FRACUNIT;}if(mode==3)mo.flags|=MF_NOCLIP;
		if(mode==4){mo.z=4*FRACUNIT;mo.momz=-16*FRACUNIT;}if(mode==5){mo.z=136*FRACUNIT;mo.momz=-4*FRACUNIT;}
		if(mode==6||mode==12)mo.x=248*FRACUNIT;if(mode==7||mode==8){mo.x=-8*FRACUNIT;mo.z=80*FRACUNIT;}
		if(mode==9){mo.flags=0;mo.z=0;}if(mode==10){mo.flags=MF_CORPSE|MF_DROPOFF;mo.x=-8*FRACUNIT;mo.floorz=mo.z=32*FRACUNIT;mo.ceilingz=96*FRACUNIT;}
		gameversion=game?0:1;M_ClearRandom();prndindex=(mode*17+sx*7+sy)&255;
		for(int tick=0;tick<3;tick++){
			tries=sounds=0;if(!mo.removed){if(mo.momx||mo.momy||(mo.flags&MF_SKULLFLY))P_XYMovement(&mo);if(!mo.removed&&(mo.z!=mo.floorz||mo.momz))P_ZMovement(&mo);}
			printf("%d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",game,mode,sx,sy,tick,mo.x,mo.y,mo.z,mo.momx,mo.momy,mo.momz,mo.floorz,mo.ceilingz,mo.flags,mo.tics,mo.phase,mo.removed,prndindex,sounds,tries);
		}
	}
	return 0;
}
