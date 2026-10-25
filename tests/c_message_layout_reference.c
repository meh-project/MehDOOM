// Observe glyph calls from the original message layout and text routines.
#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <stdbool.h>
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define HU_FONTSTART 33
#define HU_FONTSIZE 63
#define SHORT(x) (x)
typedef bool boolean;
typedef struct { int width,height,code; } patch_t;
static patch_t glyphs[HU_FONTSIZE],*hu_font[HU_FONTSIZE];
static const char *messageString;
static int calls[2048][3],count;
static void V_DrawPatchDirect(int x,int y,patch_t *patch) { calls[count][0]=patch->code;calls[count][1]=x;calls[count++][2]=y; }
static void M_StringCopy(char *dest,const char *src,size_t size) { snprintf(dest,size,"%s",src); }
#include "text.inc"
static void DrawMessage(void)
{
	int start,y,i,x;
	char string[80];
	boolean messageToPrint=true;
#include "message.inc"
}
int main(void)
{
	const int lengths[]={0,1,2,15,40,79,80,120,160};
	const char alphabet[]="Hello WORLD! 0123456789_'()\t\177";
	for(int step=0;step<512;step++) {
		int height=3+step%8;
		for(int i=0;i<HU_FONTSIZE;i++) { glyphs[i]=(patch_t){1+((i+33)*17+step)%9,height,i+33};hu_font[i]=&glyphs[i]; }
		char message[1024];int at=0;
		for(int line=0;line<step%6+1;line++) {
			if(line)message[at++]='\n';
			int length=lengths[(step/6+line)%9];
			for(int j=0;j<length;j++)message[at++]=alphabet[(step+j*7+line)% (sizeof(alphabet)-1)];
		}
		if(step%7==0)message[at++]='\n';message[at]=0;
		if(step%17==0)message[at/2]=0;
		messageString=message;count=0;DrawMessage();printf("%d %d ",step,height);
		if(!message[0])putchar('-');else for(const unsigned char *p=(unsigned char *)message;*p;p++)printf("%02x",*p);
		printf(" %d",count);for(int i=0;i<count;i++)printf(" %d %d %d",calls[i][0],calls[i][1],calls[i][2]);putchar('\n');
	}
	return 0;
}
