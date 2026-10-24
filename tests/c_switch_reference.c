// Original switch initialisation/selection and button starts, with stable texture
// IDs and two distinct front sides. Sound records the original pointer's sector.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "p_local.h"
#include "doomstat.h"
#include "s_sound.h"
#include "sounds.h"
#define DEH_String(x) (x)
GameMode_t gamemode;
int switchlist[MAXSWITCHES*2],numswitches;
button_t buttonlist[MAXBUTTONS];
static sector_t world[2];static side_t wall[2];side_t *sides=wall;
static line_t line_data[2];line_t *lines=line_data;static int sound_count,sound_origin;
int R_TextureNumForName(const char *name);
void I_Error(const char *message,...) { (void)message;abort(); }
void S_StartSound(void *origin,int sound) { if(sound!=sfx_swtchn || sound_count++)abort();sound_origin=origin==NULL?0:origin==&world[0].soundorg?1:origin==&world[1].soundorg?2:-99; }
#include "switch.inc"
int R_TextureNumForName(const char *name) { for(int i=0;i<40;i++){if(!strcmp(name,alphSwitchList[i].name1))return i*2;if(!strcmp(name,alphSwitchList[i].name2))return i*2+1;}abort(); }
int main(int argc,char **argv)
{
	(void)argv;if(argc>1){for(int tier=1;tier<=3;tier++){gamemode=tier==1?shareware:tier==2?retail:commercial;P_InitSwitchList();for(int i=0;i<numswitches*2;i++){int id=switchlist[i];printf("%d %d %s\n",tier,i,id%2?alphSwitchList[id/2].name2:alphSwitchList[id/2].name1);}}return 0;}
	for(int n=0;n<8192;n++) {
		int tier=n/257%3+1;gamemode=tier==1?shareware:tier==2?retail:commercial;P_InitSwitchList();memset(buttonlist,0,sizeof buttonlist);memset(wall,0,sizeof wall);memset(line_data,0,sizeof line_data);
		for(int side=0;side<2;side++){lines[side].sidenum[0]=side;lines[side].frontsector=&world[side];wall[side].sector=&world[side];int textures[3];for(int part=0;part<3;part++)textures[part]=(n*(side+3)+n/(part+1)+part*17+side*11)%81;if(n%97==0){textures[0]=79;textures[1]=0;textures[2]=1;}wall[side].toptexture=textures[0];wall[side].midtexture=textures[1];wall[side].bottomtexture=textures[2];}
		int previous=n/23%3;if(previous)P_StartButton(&lines[previous-1],(bwhere_e)(n%3),0,17);
		int side=n/13%2,repeat=n/17%2;lines[side].special=repeat?63:11;sound_count=sound_origin=0;P_ChangeSwitchTexture(&lines[side],repeat);
		int active=0;for(int i=0;i<MAXBUTTONS;i++)if(buttonlist[i].btimer)active++;
		printf("%d %d %d %d %d %d %d",n,wall[side].toptexture,wall[side].midtexture,wall[side].bottomtexture,sound_count,sound_origin,active);
		for(int i=0;i<2;i++){button_t *b=&buttonlist[i];if(b->btimer)printf(" %ld %d %d %d",b->line-lines,b->where,b->btexture,b->btimer);else printf(" -1 0 0 0");}putchar('\n');
	}
	return 0;
}
