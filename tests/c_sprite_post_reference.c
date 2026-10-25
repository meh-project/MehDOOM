// Observe original masked posts and their ordinary/fuzz pixel columns.
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define FUZZTABLE 50
#define FUZZOFF SCREENWIDTH
typedef struct { byte topdelta,length,unused; } column_t;
static pixel_t frame[64000],*ylookup[200],colormaps[34*256];
static int columnofs[320],viewheight,centery,dc_x,dc_yl,dc_yh,fuzzpos;
static fixed_t dc_iscale,dc_texturemid,spryscale,sprtopscreen;
static byte *dc_source,*dc_colormap;
static short floorclip[320],ceilingclip[320],*mfloorclip=floorclip,*mceilingclip=ceilingclip;
static void (*colfunc)(void);
#include "draw-post.inc"
#include "masked-post.inc"
static byte written[200];
static void observe_column(void)
{
	for(int y=dc_yl;y<=dc_yh;y++) written[y]=1;
	R_DrawColumn();
}
static byte patches[8][1024];
static int add_post(byte *data,int at,int top,int length,int pattern)
{
	data[at++]=top; data[at++]=length; data[at++]=0;
	for(int i=0;i<length;i++) data[at++]=(pattern*17+top+i*13)&255;
	data[at++]=0; return at;
}
static void make_patch(int pattern)
{
	byte *data=patches[pattern];
	for(int i=0;i<1024;i++) data[i]=(i*11+pattern*17)&255;
	for(int i=0;i<12;i++) data[i]=0;
	data[0]=1; data[2]=200; data[8]=12;
	int at=12;
	switch(pattern) {
		case 0: at=add_post(data,at,0,128,pattern); break;
		case 1: at=add_post(data,at,0,16,pattern); at=add_post(data,at,16,32,pattern); break;
		case 2: at=add_post(data,at,1,3,pattern); at=add_post(data,at,17,7,pattern); at=add_post(data,at,81,31,pattern); at=add_post(data,at,150,0,pattern); break;
		case 3: for(int top=0;top<32;top+=2) at=add_post(data,at,top,1,pattern); break;
		case 4: at=add_post(data,at,100,60,pattern); at=add_post(data,at,180,20,pattern); break;
		case 5: at=add_post(data,at,191,9,pattern); break;
		case 6: at=add_post(data,at,0,40,pattern); at=add_post(data,at,20,40,pattern); break;
		case 7: break;
	}
	data[at]=255;
	printf("P %d ",pattern); for(int i=0;i<1024;i++) printf("%02x",data[i]); putchar('\n');
}
int main(int argc,char **argv)
{
	int masked=argc>1 && strcmp(argv[1],"masked")==0;
	for(int y=0;y<200;y++) ylookup[y]=frame+y*320;
	for(int x=0;x<320;x++) columnofs[x]=x;
	for(int i=0;i<34*256;i++) colormaps[i]=((i%256)*3+i/256*17)&255;
	for(int pattern=0;pattern<8;pattern++) make_patch(pattern);
	const fixed_t scales[]={FRACUNIT/16,FRACUNIT/3,FRACUNIT/2,FRACUNIT-1,FRACUNIT,FRACUNIT+1,2*FRACUNIT,7*FRACUNIT/2,16*FRACUNIT};
	const fixed_t mids[]={-100*FRACUNIT,-1,0,32*FRACUNIT+123,80*FRACUNIT,128*FRACUNIT+19,256*FRACUNIT};
	const int shifts[]={0,-50,50};
	for(int n=0;n<4096;n++) {
		int pattern=n/2%8,shadow=masked?0:n%2,height=(n/108%2)?168:200,center=height/2+shifts[n/216%3];
		int tops[]={-1,0,20,80},bottoms[]={height,height-1,100,30};
		int top=tops[n/17%4],bottom=bottoms[n/23%4],light=n/31%34,phase=n*7%50;
		fixed_t scale=scales[n/12%9],mid=mids[n/648%7];
		dc_x=n*11%320; for(int y=0;y<200;y++) frame[y*320+dc_x]=(y*13+dc_x*7+n)&255;
		viewheight=height; centery=center; spryscale=scale; dc_iscale=masked?0xffffffffu/(uint32_t)scale:FixedDiv(FRACUNIT,scale); dc_texturemid=mid;
		sprtopscreen=center*FRACUNIT-FixedMul(mid,scale); floorclip[dc_x]=bottom; ceilingclip[dc_x]=top;
		memset(written,0,sizeof written);
		fuzzpos=phase; dc_colormap=colormaps+light*256; colfunc=shadow?R_DrawFuzzColumn:observe_column;
		R_DrawMaskedColumn((column_t *)(patches[pattern]+12));
		printf("%c %d %d %d %d %d %d %d %d %d %d %d %d ",masked?'M':'C',n,pattern,height,center,scale,mid,top,bottom,light,shadow,phase,fuzzpos);
		for(int y=0;y<200;y++) printf("%02x",frame[y*320+dc_x]);
		if(masked) { putchar(' '); for(int y=0;y<200;y++) putchar('0'+written[y]); }
		putchar('\n');
	}
	return 0;
}
