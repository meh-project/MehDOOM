// Observe the original horizontal projection block, including flip and clipping.
#include <stdio.h>
#include <stdint.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
typedef struct { fixed_t x,y,z; int flags; } mobj_t;
typedef struct { int mobjflags,x1,x2,patch; fixed_t scale,gx,gy,gz,gzt,texturemid,startfrac,xiscale; } vissprite_t;
static mobj_t object,*thing=&object;
static vissprite_t result;
static int present,viewwidth,detailshift,lump;
static fixed_t centerxfrac,viewz,spriteoffset[1],spritewidth[1],spritetopoffset[1];
static vissprite_t *R_NewVisSprite(void) { present=1; return &result; }
static void project_columns(fixed_t tx,fixed_t xscale,int flip)
{
	int x1,x2; fixed_t iscale; vissprite_t *vis;
#include "sprite-columns.inc"
}
int main(void)
{
	const int widths[]={320,426,568},patchwidths[]={1,3,17,32,73,128};
	const fixed_t scales[]={FRACUNIT/32,FRACUNIT/8,FRACUNIT/2,FRACUNIT-1,FRACUNIT,FRACUNIT+1,3*FRACUNIT/2,5*FRACUNIT,40*FRACUNIT};
	uint32_t random=0x7651abcd;
	for(int n=0;n<8192;n++) {
		viewwidth=widths[n/2048%3]; centerxfrac=viewwidth/2*FRACUNIT;
		int width=patchwidths[n/2%6],offsets[]={-10,0,1,width/2,width,width+12},left=offsets[n/12%6],flip=n%2;
		random=random*1664525u+1013904223u; fixed_t side=(int32_t)(random%(1024*FRACUNIT))-512*FRACUNIT;
		fixed_t scale=scales[n/72%9]; spritewidth[0]=width*FRACUNIT; spriteoffset[0]=left*FRACUNIT; present=0;
		project_columns(side,scale,flip);
		printf("%d %d %d %d %d %d %d %d",n,viewwidth,scale,side,width,left,flip,present);
		if(present) printf(" %d %d %d %d",result.x1,result.x2,result.startfrac,result.xiscale);
		putchar('\n');
	}
	return 0;
}
