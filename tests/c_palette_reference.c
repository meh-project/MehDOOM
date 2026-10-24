/* Actual pinned status-bar palette selection, using a captured palette sink. */
#include <stdint.h>
#include <stdio.h>
typedef uint8_t byte;
#define STARTREDPALS 1
#define STARTBONUSPALS 9
#define NUMREDPALS 8
#define NUMBONUSPALS 4
#define RADIATIONPAL 13
#define pw_strength 0
#define pw_ironfeet 1
#define exe_chex 1
#define PU_CACHE 0
static int gameversion,lu_palette,st_palette=-1,selected;
static byte palettes[14*768];
struct player { int damagecount,bonuscount,powers[2]; } player;
static struct player *plyr=&player;
static void *W_CacheLumpNum(int lump,int tag) { return palettes; }
static void I_SetPalette(byte *palette) { selected=(int)(palette-palettes)/768; }
#include "palette-reference.inc"
int main(void) {
 int strengths[]={0,1,63,64,255,256,511,512,703,704,767,768,900};
 int damage[]={0,1,7,8,9,55,56,64,100},bonus[]={0,1,7,8,9,16,24,100},suit[]={0,7,8,120,128,129,1000};
 for(int s=0;s<13;s++) for(int d=0;d<9;d++) for(int b=0;b<8;b++) for(int r=0;r<7;r++) {
  player.powers[0]=strengths[s]; player.damagecount=damage[d]; player.bonuscount=bonus[b]; player.powers[1]=suit[r];
  ST_doPaletteStuff(); printf("%d\n",selected);
 }
}
