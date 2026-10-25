// Original psprite projection, post clipping, colour columns and fuzz drawing.
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
static int frame_width=320;
#define SCREENWIDTH frame_width
#define SCREENHEIGHT 200
#define FUZZTABLE 50
#define FUZZOFF 320
#define FF_FRAMEMASK 0x7fff
#define FF_FULLBRIGHT 0x8000
#define BASEYCENTER 100
#define MAXLIGHTSCALE 48
#define MF_TRANSLATION 0x0c000000
#define MF_TRANSSHIFT 26
#define SHORT(x) (x)
#define LONG(x) (x)
#define PU_CACHE 0
typedef struct { byte topdelta,length,unused; } column_t;
typedef struct { short width,height,left,top; int columnofs[3]; } patch_t;
typedef struct { int sprite,frame; } state_t;
typedef struct { state_t *state; fixed_t sx,sy; } pspdef_t;
typedef struct { int lump[8]; boolean flip[8]; } spriteframe_t;
typedef struct { spriteframe_t *spriteframes; } spritedef_t;
typedef struct { int mobjflags,x1,x2,patch; fixed_t texturemid,scale,xiscale,startfrac; byte *colormap; } vissprite_t;
static pixel_t frame[568*200],*ylookup[200],colormaps[34*256];
static int columnofs[568],viewheight,centery,dc_x,dc_yl,dc_yh,fuzzpos;
static fixed_t dc_iscale,dc_texturemid,spryscale,sprtopscreen;
static byte *dc_source,*dc_colormap,*dc_translation,*translationtables;
static short floorclip[568],ceilingclip[568],*mfloorclip=floorclip,*mceilingclip=ceilingclip;
static void (*colfunc)(void),(*basecolfunc)(void),(*fuzzcolfunc)(void),(*transcolfunc)(void);
#include "weapon-columns.inc"
// Retain the classic 320-pixel psprite scale on an expanded canvas.
#undef SCREENWIDTH
#define SCREENWIDTH 320
static int viewwidth,detailshift,firstspritelump;
static fixed_t centerxfrac,centeryfrac,pspritescale=FRACUNIT,pspriteiscale=FRACUNIT;
static spriteframe_t spriteframe;
static spritedef_t sprites[]={{&spriteframe}};
static fixed_t spriteoffset[]={FRACUNIT},spritewidth[]={3*FRACUNIT},spritetopoffset[]={2*FRACUNIT};
enum { pw_invisibility=2 };
static struct { int powers[6]; } player,*viewplayer=&player;
static byte *fixedcolormap,*spritelights[48],patchdata[512];
static void *W_CacheLumpNum(int lump,int tag) { (void)lump; (void)tag; return patchdata; }
#include "weapon-raster.inc"
static int addpost(int at,int top,int length,int colour)
{
	patchdata[at++]=top; patchdata[at++]=length; patchdata[at++]=0;
	for(int i=0;i<length;i++) patchdata[at++]=colour+i;
	patchdata[at++]=0; return at;
}
static void makepatch(void)
{
	patch_t *patch=(patch_t *)patchdata; patch->width=3; patch->height=6; patch->left=1; patch->top=2; int at=20;
	patch->columnofs[0]=at; at=addpost(at,0,6,40); patchdata[at++]=255;
	patch->columnofs[1]=at; at=addpost(at,0,2,60); at=addpost(at,4,2,64); patchdata[at++]=255;
	patch->columnofs[2]=at; at=addpost(at,1,3,81); at=addpost(at,2,2,92); patchdata[at++]=255;
	printf("P "); for(int i=0;i<512;i++) printf("%02x",patchdata[i]); putchar('\n');
}
int main(void)
{
	makepatch(); for(int i=0;i<34*256;i++) colormaps[i]=((i%256)*3+i/256*17)&255;
	for(int i=0;i<48;i++) spritelights[i]=colormaps+5*256;
	basecolfunc=R_DrawColumn; fuzzcolfunc=R_DrawFuzzColumn; transcolfunc=R_DrawColumn;
	const int widths[]={320,426,568},xs[]={-3,0,1,159,318,320,400},ys[]={-3,0,1,32,100,127,168,200},fractions[]={0,1,32767,32768,32769,65535};
	state_t state={0}; pspdef_t weapon={.state=&state};
	for(int n=0;n<1024;n++) {
		frame_width=widths[n/128%3]; viewwidth=frame_width; viewheight=(n/16%2)?168:200; centery=viewheight/2; centeryfrac=centery*FRACUNIT; centerxfrac=frame_width/2*FRACUNIT;
		for(int i=0;i<frame_width*200;i++) frame[i]=17;
		for(int y=0;y<200;y++) ylookup[y]=frame+y*frame_width;
		for(int x=0;x<frame_width;x++) { columnofs[x]=x; floorclip[x]=viewheight; ceilingclip[x]=-1; }
		for(int i=0;i<50;i++) fuzzoffset[i]=fuzzoffset[i]<0?-frame_width:frame_width;
		weapon.sx=xs[n/2%7]*FRACUNIT+fractions[n/14%6]; weapon.sy=ys[n/84%8]*FRACUNIT+fractions[n/11%6];
		int flip=n%2,full=n/3%2,fixed=n/5%2,invisible=(n/7%2)?1000:0,phase=n*7%50;
		spriteframe.flip[0]=flip; state.frame=full?FF_FULLBRIGHT:0; fixedcolormap=fixed?colormaps+32*256:NULL; player.powers[pw_invisibility]=invisible; fuzzpos=phase; colfunc=basecolfunc;
		R_DrawPSprite(&weapon); int count=0;
		for(int i=0;i<frame_width*200;i++) if(frame[i]!=17) count++;
		printf("C %d %d %d %d %d %d %d %d %d %d %d %d",n,frame_width,viewheight,weapon.sx,weapon.sy,flip,full,fixed,invisible,phase,fuzzpos,count);
		for(int i=0;i<frame_width*200;i++) if(frame[i]!=17) printf(" %d %u",i,frame[i]); putchar('\n');
	}
	return 0;
}
