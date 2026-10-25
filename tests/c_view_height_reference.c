// Observe original view setup and masked weapon-column clipping.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define FIELDOFVIEW 2048
#define LIGHTLEVELS 16
#define MAXLIGHTSCALE 48
#define NUMCOLORMAPS 32
#define DISTMAP 2
#define BASEYCENTER 100
#define FF_FRAMEMASK 0x7fff
#define FF_FULLBRIGHT 0x8000
static boolean setsizeneeded;
static int setblocks,setdetail,scaledviewwidth,viewheight,detailshift,viewwidth,centerx,centery;
static fixed_t centerxfrac,centeryfrac,projection,pspritescale,pspriteiscale;
static fixed_t yslope[200],distscale[320];
static int viewangletox[4096];
static angle_t xtoviewangle[321],clipangle;
static short screenheightarray[320];
static byte colormaps[32*256],*scalelight[16][48];
static void R_DrawColumn(void) {}
static void R_DrawColumnLow(void) {}
static void R_DrawFuzzColumn(void) {}
static void R_DrawFuzzColumnLow(void) {}
static void R_DrawTranslatedColumn(void) {}
static void R_DrawTranslatedColumnLow(void) {}
static void R_DrawSpan(void) {}
static void R_DrawSpanLow(void) {}
static void (*colfunc)(void),(*basecolfunc)(void),(*fuzzcolfunc)(void),(*transcolfunc)(void),(*spanfunc)(void);
static void R_InitBuffer(int width,int height) { (void)width; (void)height; }
#include "view-size.inc"

typedef struct { int sprite,frame; } state_t;
typedef struct { state_t *state; fixed_t sx,sy; } pspdef_t;
typedef struct { int lump[8]; boolean flip[8]; } spriteframe_t;
typedef struct { spriteframe_t *spriteframes; } spritedef_t;
typedef struct { int mobjflags,x1,x2,patch; fixed_t texturemid,scale,xiscale,startfrac; byte *colormap; } vissprite_t;
typedef struct { byte topdelta,length,unused; } column_t;
static spriteframe_t spriteframe;
static spritedef_t sprites[]={{&spriteframe}};
static fixed_t spriteoffset[1],spritewidth[]={FRACUNIT},spritetopoffset[1];
enum { pw_invisibility=2 };
static struct { int powers[6]; } player,*viewplayer=&player;
static byte *fixedcolormap,*spritelights[48],*dc_source;
static int dc_x,dc_yl,dc_yh,first,last;
static fixed_t dc_texturemid,spryscale,sprtopscreen;
static short ceilingclip[320],*mceilingclip=ceilingclip,*mfloorclip=screenheightarray;
static void R_DrawMaskedColumn(column_t *column);
static void observe_column(void) { first=dc_yl; last=dc_yh; }
static void R_DrawVisSprite(vissprite_t *vis,int x1,int x2)
{
	(void)x2;
	// R_DrawVisSprite's original transform feeds the extracted column routine.
	dc_x=x1; dc_texturemid=vis->texturemid; spryscale=vis->scale;
	sprtopscreen=centeryfrac-FixedMul(dc_texturemid,spryscale);
	byte post[]={0,3,0,55,55,55,0,255,0,0,0};
	colfunc=observe_column; R_DrawMaskedColumn((column_t *)post);
}
#include "psprite.inc"

int main(void)
{
	state_t state={0}; pspdef_t weapon={.state=&state,.sx=160*FRACUNIT};
	for(int x=0;x<320;x++) ceilingclip[x]=-1;
	for(int block=10;block<=11;block++) {
		setblocks=block; R_ExecuteSetViewSize();
		for(int y=0;y<viewheight;y++) printf("S %d %d %d %d\n",viewheight,y,centery,yslope[y]);
		int positions[]={0,1,32,100,128,180,200},offsets[]={-10,0,20};
		for(size_t p=0;p<sizeof positions/sizeof *positions;p++) for(size_t o=0;o<sizeof offsets/sizeof *offsets;o++) {
			weapon.sy=positions[p]*FRACUNIT; spritetopoffset[0]=offsets[o]*FRACUNIT; first=last=-1;
			R_DrawPSprite(&weapon);
			printf("P %d %d %d %d %d\n",viewheight,positions[p],offsets[o],first,last);
		}
	}
	return 0;
}
