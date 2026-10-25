#include <stdio.h>
#include <stdbool.h>
#include <stdint.h>
#define DEMOMARKER 128
typedef struct { int8_t forwardmove,sidemove; int16_t angleturn; uint8_t buttons; } ticcmd_t;
static unsigned char *demo_p;
static bool longtics,ended;
static void G_CheckDemoStatus(void) { ended=true; }
#include "demo.inc"
int main(void)
{
	for(int n=0;n<4096;n++) {
		longtics=(n/256)%2;int forward=n%255-127,side=n*17%256;
		unsigned char data[]={(unsigned char)forward,(unsigned char)side,(unsigned char)(n*31),(unsigned char)(n*47),(unsigned char)(n*59),128};
		if(!longtics)data[4]=128;
		demo_p=data;ended=false;ticcmd_t cmd={0};G_ReadDemoTiccmd(&cmd);int used=(int)(demo_p-data);G_ReadDemoTiccmd(&cmd);
		printf("%d %d %d %d %d %d %d %d %d %d %d %d\n",longtics?111:109,data[0],data[1],data[2],data[3],data[4],cmd.forwardmove,cmd.sidemove,cmd.angleturn,cmd.buttons,used,ended);
	}
	return 0;
}
