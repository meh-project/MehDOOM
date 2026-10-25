/* Actual pinned fuzz columns, including border clipping and shared phase. */
#include <stdint.h>
#include <stdio.h>
typedef uint8_t pixel_t;
#define FUZZTABLE 50
#define SCREENWIDTH 320
#define FUZZOFF SCREENWIDTH
static pixel_t frame[64000],colormaps[34*256],*ylookup[200];
static int columnofs[320],viewheight=200,dc_x,dc_yl,dc_yh,fuzzpos;
#include "fuzz-reference.inc"
static uint32_t hash(void) { uint32_t h=2166136261u; for(int i=0;i<64000;i++) h=(h^frame[i])*16777619u; return h; }
int main(void) {
 for(int i=0;i<34*256;i++) colormaps[i]=((i%256)*3+i/256*17)&255;
 for(int y=0;y<200;y++) ylookup[y]=frame+y*320;
 for(int x=0;x<320;x++) columnofs[x]=x;
 for(int profile=0;profile<2;profile++) {
 viewheight=profile==0?200:168; fuzzpos=0;
 for(int i=0;i<64000;i++) frame[i]=(i*13+i/320*7)&255;
 for(int n=0;n<180;n++) {
  dc_x=n*17%320; dc_yl=n%4==0?0:n*11%(viewheight-20); dc_yh=n%3==0?viewheight-1:dc_yl+13; if(dc_yh>=viewheight) dc_yh=viewheight-1;
  R_DrawFuzzColumn(); printf("%u %d\n",hash(),fuzzpos);
 }
 }
}
