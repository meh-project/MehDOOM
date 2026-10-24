// Actual bunny scroll and column renderer with opaque synthetic Doom patches.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define PU_LEVEL 0
#define PU_CACHE 1
#define LONG(x) (x)
#define DEH_String(x) (x)
#define DEH_snprintf snprintf
typedef unsigned char byte;
typedef byte pixel_t;
typedef struct { int16_t width,height,leftoffset,topoffset; int32_t columnofs[]; } patch_t;
typedef struct { byte topdelta,length,unused; } column_t;
static byte framebuffer[320*200];
static pixel_t *I_VideoBuffer=framebuffer;
static patch_t *pictures[2],*ends[7];
static unsigned int finalecount;
enum {sfx_pistol=1};
static int sound_count;
static patch_t *make_patch(int width,int height,int kind)
{
	int post=height+5;patch_t *patch=calloc(1,8+width*4+width*post);if(!patch)abort();patch->width=width;patch->height=height;
	for(int x=0;x<width;x++){int at=8+width*4+x*post;patch->columnofs[x]=at;byte *p=(byte*)patch+at;p[1]=height;for(int y=0;y<height;y++)p[3+y]=kind<3?(kind*37+x)&255:200+kind-3;p[height+4]=255;}
	return patch;
}
static patch_t *W_CacheLumpName(const char *name,int tag)
{
	if(!strcmp(name,"PFUB2") && tag==PU_LEVEL)return pictures[1];
	if(!strcmp(name,"PFUB1") && tag==PU_LEVEL)return pictures[0];
	if(!strncmp(name,"END",3) && strlen(name)==4 && name[3]>='0' && name[3]<='6' && tag==PU_CACHE)return ends[name[3]-'0'];
	abort();
}
static void V_MarkRect(int x,int y,int width,int height) {if(x || y || width!=320 || height!=200)abort();}
static void S_StartSound(void *origin,int sound) {if(origin || sound!=sfx_pistol)abort();sound_count++;}
static void V_DrawPatch(int x,int y,patch_t *patch)
{
	x-=patch->leftoffset;y-=patch->topoffset;
	for(int col=0;col<patch->width;col++) {byte *p=(byte*)patch+patch->columnofs[col];while(p[0]!=255){for(int i=0;i<p[1];i++){int dx=x+col,dy=y+p[0]+i;if(dx>=0 && dx<320 && dy>=0 && dy<200)framebuffer[dy*320+dx]=p[3+i];}p+=p[1]+4;}}
}
#include "bunny.inc"
int main(void)
{
	int counts[]={0,229,230,231,232,233,869,870,871,1129,1130,1179,1180,1184,1185,1186,1190,1195,1200,1205,1210,1211,1300,1205,1190,1185,1130,1180,1210,1210,1200,1211};
	pictures[0]=make_patch(320,200,1);pictures[1]=make_patch(320,200,2);for(int i=0;i<7;i++)ends[i]=make_patch(3,2,i+3);
	for(int group=0;group<16;group++)for(int step=0;step<32;step++){
		int index=group%4==0?step:group%4==1?31-step:group%4==2?step*7%32:(step*13+5)%32;
		finalecount=counts[index];sound_count=0;F_BunnyScroll();uint64_t hash=0;for(int i=0;i<320*200;i++)hash=(hash*33+framebuffer[i])%2147483647;
		printf("%d %d %u %d %llu\n",group,step,finalecount,sound_count,(unsigned long long)hash);
	}
	free(pictures[0]);free(pictures[1]);for(int i=0;i<7;i++)free(ends[i]);return 0;
}
