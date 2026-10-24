// Test-only oracle: actual pinned f_wipe.c functions and cosmetic random stream.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "doomtype.h"
#include "../reference/chocolate-doom/src/doom/m_random.c"
#define PU_STATIC 0
static void *Z_Malloc(size_t bytes, int tag, void *user) { return malloc(bytes); }
static void Z_Free(void *ptr) { free(ptr); }
static pixel_t *wipe_scr_start, *wipe_scr_end, *wipe_scr;
static int *y;
#include "melt-reference.inc"
static unsigned int hash(void) {
	unsigned int out=2166136261u;
	for (int i=0;i<64000;i++) out=(out^wipe_scr[i])*16777619u;
	return out;
}
int main(void) {
	for (int scenario=0;scenario<8;scenario++) {
		M_ClearRandom(); for (int i=0;i<scenario*31;i++) M_Random();
		wipe_scr_start=malloc(64000); wipe_scr_end=malloc(64000); wipe_scr=malloc(64000);
		for (int i=0;i<64000;i++) { wipe_scr_start[i]=(i*13+i/320*7)&255; wipe_scr_end[i]=(i*3+i/320*11+91)&255; }
		wipe_initMelt(320,200,1);
		for (int step=0;step<60;step++) {
			int ticks=scenario%3+1, done=wipe_doMelt(320,200,ticks);
			printf("%d %d %d %u %d",scenario,step,done,hash(),rndindex);
			for (int i=0;i<160;i++) printf(" %d",y[i]); putchar('\n');
		}
		wipe_exitMelt(320,200,1); free(wipe_scr);
	}
	return 0;
}
