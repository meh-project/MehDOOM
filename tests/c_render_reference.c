// Test-only oracle using routines extracted from the pinned C source.
#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"

#define FIELDOFVIEW 2048
#define SCREENWIDTH 320
typedef struct { fixed_t x,y,dx,dy; } node_t;
static fixed_t viewx, viewy, rw_distance, projection=160*FRACUNIT;
static angle_t viewangle, rw_normalangle, clipangle;
static int detailshift=0, viewwidth=320, centerx=160;
static fixed_t centerxfrac=160*FRACUNIT;
static int viewangletox[4096];
static angle_t xtoviewangle[321];
#include "render-reference.inc"

static pixel_t framebuffer[320*200], *ylookup[200];
static int columnofs[320], dc_x=160, dc_yl=0, dc_yh=199, centery=100;
static fixed_t dc_iscale, dc_texturemid;
static byte column[128], flat[4096], colours[256], *dc_source=column, *dc_colormap=colours;
static int ds_y=100, ds_x1=0, ds_x2=319;
static fixed_t ds_xfrac, ds_yfrac, ds_xstep, ds_ystep;
static byte *ds_source=flat, *ds_colormap=colours;
#include "draw-reference.inc"

int main(void)
{
	R_InitTextureMapping();
	for (int i=0;i<4096;i++) printf("%d\n",viewangletox[i]);
	for (int i=0;i<321;i++) printf("%u\n",xtoviewangle[i]);
	int points[]={-32000,-128,-1,0,1,128,32000};
	for (int i=0;i<7;i++) for (int j=0;j<7;j++) {
		fixed_t x=points[i]*FRACUNIT, y=points[j]*FRACUNIT;
		printf("%u\n",R_PointToAngle(x,y));
		printf("%d\n",R_PointToDist(x,y));
	}
	for (int dx=-1;dx<=1;dx++) for (int dy=-1;dy<=1;dy++) {
		if (!dx && !dy) continue;
		node_t node={17*FRACUNIT,-23*FRACUNIT,dx*128*FRACUNIT,dy*64*FRACUNIT};
		for (int i=0;i<7;i++) for (int j=0;j<7;j++)
			printf("%d\n",R_PointOnSide(points[i]*FRACUNIT,points[j]*FRACUNIT,&node));
	}
	for (int a=0;a<8;a++) for (int b=0;b<8;b++) for (int d=1;d<=4;d++) for (int x=0;x<=320;x+=80) {
		viewangle=(uint32_t)a*(ANG90/2); rw_normalangle=(uint32_t)b*(ANG90/2); rw_distance=d*64*FRACUNIT;
		printf("%d\n",R_ScaleFromGlobalAngle(viewangle+xtoviewangle[x]));
	}
	for (int y=0;y<200;y++) ylookup[y]=framebuffer+y*320;
	for (int x=0;x<320;x++) columnofs[x]=x;
	for (int i=0;i<256;i++) colours[i]=255-i;
	for (int i=0;i<128;i++) column[i]=(i*13+7)&255;
	int scales[]={FRACUNIT/8,FRACUNIT/2,FRACUNIT,2*FRACUNIT,8*FRACUNIT,64*FRACUNIT};
	int mids[]={-47*FRACUNIT,0,87*FRACUNIT,200*FRACUNIT};
	for (int s=0;s<6;s++) for (int m=0;m<4;m++) {
		dc_iscale=0xffffffffu/(uint32_t)scales[s]; dc_texturemid=mids[m]; R_DrawColumn();
		for (int y=0;y<200;y++) printf("%u\n",framebuffer[y*320+160]);
	}
	for (int i=0;i<4096;i++) flat[i]=(i*37+i/64)&255;
	for (int i=0;i<8;i++) for (int j=0;j<5;j++) {
		ds_xfrac=(i-4)*33*FRACUNIT+17; ds_yfrac=(j-2)*47*FRACUNIT+8191;
		ds_xstep=(i-4)*73123+12345; ds_ystep=(j-2)*92217+54321; R_DrawSpan();
		for (int x=0;x<320;x++) printf("%u\n",framebuffer[100*320+x]);
	}
	return 0;
}
