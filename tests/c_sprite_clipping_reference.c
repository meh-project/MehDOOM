// Original R_DrawSprite, segment side test and column rasterisers.
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <limits.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define FUZZTABLE 50
#define FUZZOFF SCREENWIDTH
#define SIL_BOTTOM 1
#define SIL_TOP 2
typedef struct { byte topdelta,length,unused; } column_t;
typedef struct { fixed_t x,y; } vertex_t;
typedef struct { vertex_t *v1,*v2; } seg_t;
typedef struct {
	int x1,x2,silhouette; fixed_t scale1,scale2,bsilheight,tsilheight;
	seg_t *curline; short *sprtopclip,*sprbottomclip,*maskedtexturecol;
	fixed_t mid;
} drawseg_t;
typedef struct { int x1,x2; fixed_t scale,gx,gy,gz,gzt,mid; int shadow; } vissprite_t;
static pixel_t frame[64000],*ylookup[200],colormaps[34*256];
static int columnofs[320],viewheight,centery,dc_x,dc_yl,dc_yh,fuzzpos;
static fixed_t dc_iscale,dc_texturemid,spryscale,sprtopscreen;
static byte *dc_source,*dc_colormap;
static short *mfloorclip,*mceilingclip;
static void (*colfunc)(void);
static byte patchdata[1024];
static drawseg_t drawsegs[8],*ds_p=drawsegs+8;
static short tops[8][320],bottoms[8][320],pending[8][320],actualtop[320],actualbottom[320];
static vertex_t vertices[8][2]; static seg_t segments[8];
static void R_RenderMaskedSegRange(drawseg_t *,int,int);
static void R_DrawVisSprite(vissprite_t *,int,int);
#include "clip-columns.inc"
#include "clip-side.inc"
#include "sprite-clipping.inc"
static void R_RenderMaskedSegRange(drawseg_t *ds,int first,int last)
{
	fixed_t step=(ds->scale2-ds->scale1)/(ds->x2-ds->x1),scale=ds->scale1+(first-ds->x1)*step;
	for(int x=first;x<=last;x++,scale+=step) if(ds->maskedtexturecol[x]!=SHRT_MAX) {
		dc_x=x; spryscale=scale; dc_iscale=0xffffffffu/(uint32_t)scale; dc_texturemid=ds->mid;
		sprtopscreen=centery*FRACUNIT-FixedMul(ds->mid,scale); mfloorclip=ds->sprbottomclip; mceilingclip=ds->sprtopclip;
		dc_colormap=colormaps+(ds-drawsegs)*256; colfunc=R_DrawColumn;
		R_DrawMaskedColumn((column_t *)(patchdata+12)); ds->maskedtexturecol[x]=SHRT_MAX;
	}
}
static void R_DrawVisSprite(vissprite_t *spr,int first,int last)
{
	for(int x=first;x<=last;x++) { actualtop[x]=mceilingclip[x]; actualbottom[x]=mfloorclip[x]; }
	spryscale=spr->scale; dc_iscale=FixedDiv(FRACUNIT,spr->scale); dc_texturemid=spr->mid;
	sprtopscreen=centery*FRACUNIT-FixedMul(spr->mid,spr->scale); dc_colormap=colormaps+12*256; colfunc=spr->shadow?R_DrawFuzzColumn:R_DrawColumn;
	for(int x=first;x<=last;x++) { dc_x=x; R_DrawMaskedColumn((column_t *)(patchdata+12)); }
}
static int addpost(int at,int top,int count)
{
	patchdata[at++]=top; patchdata[at++]=count; patchdata[at++]=0;
	for(int y=0;y<count;y++) patchdata[at++]=(top+y*13+41)&255;
	patchdata[at++]=0; return at;
}
static void clips(short *values,int first,int last)
{ for(int x=first;x<=last;x++) printf("%02x",values[x]&255); }
int main(void)
{
	for(int i=0;i<1024;i++) patchdata[i]=(i*11)&255;
	memset(patchdata,0,12); patchdata[0]=1; patchdata[2]=200; patchdata[6]=64; patchdata[8]=12;
	int at=addpost(12,0,16); at=addpost(at,20,20); at=addpost(at,50,14); patchdata[at]=255;
	printf("P "); for(int i=0;i<1024;i++) printf("%02x",patchdata[i]); putchar('\n');
	for(int y=0;y<200;y++) ylookup[y]=frame+y*320;
	for(int x=0;x<320;x++) columnofs[x]=x;
	for(int i=0;i<34*256;i++) colormaps[i]=((i%256)*3+i/256*17)&255;
	const fixed_t scales[]={FRACUNIT/4,FRACUNIT/2,FRACUNIT-1,FRACUNIT,FRACUNIT+1,2*FRACUNIT,4*FRACUNIT};
	const int zs[]={-32,0,32,80},shifts[]={0,-50,50};
	for(int n=0;n<1024;n++) {
		viewheight=n%2?168:200; centery=viewheight/2+shifts[n/2%3]; fuzzpos=n*7%50;
		for(int y=0;y<200;y++) for(int x=0;x<320;x++) frame[y*320+x]=(y*13+x*7+n)&255;
		vissprite_t spr={.x1=120+n%30,.x2=151+n%30,.scale=scales[n/6%7],.gx=(n%3-1)*64*FRACUNIT,.gy=(n/3%3-1)*64*FRACUNIT,.gz=zs[n/42%4]*FRACUNIT,.shadow=n/168%2};
		spr.gzt=spr.gz+64*FRACUNIT; spr.mid=spr.gzt-41*FRACUNIT;
		printf("C %d %d %d %d %d %d %d %d %d %d %d %d\n",n,viewheight,centery,spr.x1,spr.x2,spr.scale,spr.gx,spr.gy,spr.gz,spr.mid,spr.shadow,fuzzpos);
		for(int j=0;j<8;j++) {
			drawseg_t *ds=drawsegs+j; ds->x1=spr.x1-8+(n+j*7)%24; ds->x2=ds->x1+8+(n/7+j*3)%32;
			ds->scale1=scales[(n/11+j)%7]; ds->scale2=scales[(n/17+j*3)%7]; ds->silhouette=(n/23+j)%4;
			ds->bsilheight=zs[(n/31+j)%4]*FRACUNIT; ds->tsilheight=zs[(n/37+j*3)%4]*FRACUNIT;
			if((n+j)%9==0) { ds->bsilheight=INT_MAX; ds->tsilheight=INT_MIN; }
			vertex_t *v=vertices[j]; v[0]=(vertex_t){(j-4)*16*FRACUNIT,(n%5-2)*8*FRACUNIT}; v[1]=(vertex_t){v[0].x+(j%3-1)*64*FRACUNIT,v[0].y+(j/3-1)*64*FRACUNIT};
			segments[j]=(seg_t){v,v+1}; ds->curline=segments+j;
			ds->sprtopclip=tops[j]; ds->sprbottomclip=bottoms[j]; ds->maskedtexturecol=(n/41+j)%3?pending[j]:NULL; ds->mid=(24+j*3)*FRACUNIT+n%65536;
			for(int x=ds->x1;x<=ds->x2;x++) { tops[j][x]=(n+j+x)%80-1; bottoms[j][x]=viewheight-(n+j*3+x)%80; pending[j][x]=0; }
			printf("D %d %d %d %d %d %d %d %d %d %d %d %d %d %d ",ds->x1,ds->x2,ds->scale1,ds->scale2,ds->silhouette,ds->bsilheight,ds->tsilheight,v[0].x,v[0].y,v[1].x,v[1].y,ds->maskedtexturecol!=NULL,ds->mid,j);
			clips(tops[j],ds->x1,ds->x2); putchar(' '); clips(bottoms[j],ds->x1,ds->x2); putchar('\n');
		}
		R_DrawSprite(&spr);
		printf("R %d ",fuzzpos); clips(actualtop,spr.x1,spr.x2); putchar(' '); clips(actualbottom,spr.x1,spr.x2); putchar(' ');
		for(int y=0;y<200;y++) for(int x=spr.x1;x<=spr.x2;x++) printf("%02x",frame[y*320+x]); putchar('\n');
		for(int j=0;j<8;j++) {
			printf("W "); for(int x=drawsegs[j].x1;x<=drawsegs[j].x2;x++) putchar(pending[j][x]==SHRT_MAX?'1':'0'); putchar('\n');
		}
	}
	return 0;
}
