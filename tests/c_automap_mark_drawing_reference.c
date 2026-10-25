// Keep AM_drawMarks itself unchanged; intercept its patch calls at screen space.
#include <stdio.h>
#define AM_NUMMARKPOINTS 10
typedef struct { int x,y; } point_t;
static point_t markpoints[10];
static int marknums[10],xs[10],ys[10],drawn[10];
static int f_x,f_y,f_w,f_h=168;
#define CXMTOF(x) xs[(x)-1]
#define CYMTOF(y) ys[y]
static void V_DrawPatch(int x,int y,int number) { drawn[number]=1; }
#include "drawing.inc"
int main(void)
{
	const int widths[]={320,426,568,854};
	for(int step=0;step<1024;step++) {
		f_w=widths[step%4];
		int xpos[]={-2,-1,0,1,2,f_w-6,f_w-5,f_w-4,f_w-1,f_w,f_w+1};
		int ypos[]={-1,0,1,f_h-7,f_h-6,f_h-5,f_h-1,f_h};
		for(int i=0;i<10;i++) {
			xs[i]=xpos[(step/4+i)%11];ys[i]=ypos[(step/44+i*3)%8];
			markpoints[i].x=i<step%11?i+1:-1;markpoints[i].y=i;
			marknums[i]=i;drawn[i]=0;
		}
		AM_drawMarks();printf("%d %d",step,f_w);
		for(int i=0;i<10;i++)printf(" %d %d %d",xs[i],ys[i],drawn[i]);
		putchar('\n');
	}
	return 0;
}
