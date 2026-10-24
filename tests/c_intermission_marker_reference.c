// Actual marker bounds and variant selection with the original map nodes.
#include <stdio.h>
#include <stddef.h>
typedef int boolean;
enum {false,true};
typedef struct {int width,height,leftoffset,topoffset;} patch_t;
typedef struct {int x,y;} point_t;
typedef struct {int epsd;} wbstartstruct_t;
#define NUMEPISODES 3
#define NUMMAPS 9
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define SHORT(x) (x)
static wbstartstruct_t info,*wbs=&info;static patch_t patches[2];static int chosen;
static void V_DrawPatch(int x,int y,patch_t *patch) {(void)x;(void)y;chosen=(int)(patch-patches);}
// The reference diagnostic for a marker that cannot fit is outside this trace.
#define printf(...) ((void)0)
#include "marker.inc"
#undef printf
int main(void)
{
	int widths[]={1,16,32,64,128,256,319,320},heights[]={1,16,32,64,128,199,200};
	for(int n=0;n<8192;n++) {
		info.epsd=n%3;int node=n/3%9;patches[0]=(patch_t){widths[n/5%8],heights[n/11%7],(n/7%9-4)*16,(n/17%7-3)*8};patches[1]=(patch_t){(n/23%4+1)*16,16,n/31%3*16,8};int second=n/41%3!=0;patch_t *list[]={&patches[0],second?&patches[1]:NULL,NULL};chosen=-1;WI_drawOnLnode(node,list);
		printf("%d %d %d %d %d",n,info.epsd,node,lnodes[info.epsd][node].x,lnodes[info.epsd][node].y);for(int i=0;i<2;i++)printf(" %d %d %d %d",patches[i].width,patches[i].height,patches[i].leftoffset,patches[i].topoffset);printf(" %d %d\n",second,chosen);
	}
	return 0;
}
