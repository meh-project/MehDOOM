// Actual damage, death and explosion actions: the radius stub records the source
// pointer passed by A_Explode. Radius geometry is checked by its own C oracle.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "p_local.h"
#include "doomstat.h"
#include "sounds.h"
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#include "vile-info.inc"
#include "vile-states.inc"
player_t players[MAXPLAYERS];int consoleplayer;boolean netgame,automapactive;
skill_t gameskill=sk_medium;GameVersion_t gameversion=exe_ultimate;
fixed_t viewx,viewy;
static mobj_t objects[5];static int blast_owner;
static mobj_t *object(int id) { return id==-1?&objects[0]:id>0?&objects[id]:NULL; }
static int identity(mobj_t *p) { return p==NULL?0:p==&objects[0]?-1:(int)(p-objects); }
void I_Tactile(int a,int b,int c) { (void)a;(void)b;(void)c;abort(); }
void AM_Stop(void) { abort(); }
void P_DropWeapon(player_t *p) { (void)p;abort(); }
mobj_t *P_SpawnMobj(fixed_t x,fixed_t y,fixed_t z,mobjtype_t type) { (void)x;(void)y;(void)z;(void)type;abort(); }
boolean P_SetMobjState(mobj_t *p,statenum_t state) { if(state==S_NULL)abort();p->state=&states[state];p->tics=p->state->tics;return true; }
void P_RadiusAttack(mobj_t *spot,mobj_t *source,int damage) { if(spot!=&objects[1] || damage!=128)abort();blast_owner=identity(source); }
#include "vile-angle.inc"
#include "damage.inc"
#include "explode.inc"
int main(void)
{
	int damages[]={0,1,9,19,20,21,30,1000};int types[]={MT_PLAYER,MT_BARREL,MT_TROOP,MT_TROOP,MT_VILE};int positions[5][2]={{64,0},{0,0},{-128,0},{0,128},{128,128}};
	for(int n=0;n<8192;n++) {
		memset(objects,0,sizeof objects);memset(players,0,sizeof players);
		for(int i=0;i<5;i++){mobj_t *p=&objects[i];p->type=types[i];p->info=&mobjinfo[p->type];p->flags=p->info->flags;p->health=p->info->spawnhealth;p->height=p->info->height;p->x=positions[i][0]*FRACUNIT;p->y=positions[i][1]*FRACUNIT;p->state=&states[p->info->spawnstate];p->tics=p->state->tics;p->reactiontime=p->info->reactiontime;}
		objects[0].player=&players[0];players[0].readyweapon=wp_pistol;mobj_t *barrel=&objects[1];barrel->target=object(n/384%6-1);barrel->threshold=n/2304%2*100;
		M_ClearRandom();prndindex=(n*37+n/7)%256;mobj_t *source=object(n%6-1);P_DamageMobj(barrel,source,source,damages[n/6%8]);source=object(n/17%6-1);P_DamageMobj(barrel,source,source,damages[n/48%8]);A_Explode(barrel);
		printf("%d %d %d %d %ld %d %d %d %d %d %d %d %d %d\n",n,barrel->flags,barrel->health,barrel->height,barrel->state-states,barrel->tics,barrel->threshold,barrel->reactiontime,barrel->momx,barrel->momy,barrel->momz,identity(barrel->target),prndindex,blast_owner);
	}
	return 0;
}
