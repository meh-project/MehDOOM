// Run the pinned F_TextWrite against a synthetic font and tiled background.
#include <ctype.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#define TEXTSPEED 3
#define HU_FONTSTART 33
#define HU_FONTSIZE 63
#define PU_CACHE 0
#define SHORT(x) (x)
typedef unsigned char byte;
typedef byte pixel_t;
typedef struct { int width, colour; } patch_t;
static byte background[4096], framebuffer[320 * 200];
static pixel_t *I_VideoBuffer = framebuffer;
static patch_t glyphs[HU_FONTSIZE], *hu_font[HU_FONTSIZE];
static unsigned int finalecount;
static const char *finaletext, *finaleflat = "FLOOR";
static byte *W_CacheLumpName(const char *name, int tag)
{
	if (strcmp(name, "FLOOR") || tag != PU_CACHE) abort();
	return background;
}
static void V_MarkRect(int x, int y, int width, int height)
{
	if (x || y || width != 320 || height != 200) abort();
}
static void V_DrawPatch(int x, int y, patch_t *patch)
{
	if (y >= 0 && y < 200)
		for (int i = 0; i < patch->width; i++)
			if (x + i >= 0 && x + i < 320) framebuffer[y * 320 + x + i] = patch->colour;
}
#include "finale-text.inc"
int main(void)
{
	char edge[400], exact[400], lines[400];
	memset(edge, 'A', 110); strcpy(edge + 110, "\nSHOULD NOT APPEAR");
	memset(exact, 'A', 102); strcpy(exact + 102, "B\nEXACT EDGE");
	for (int i = 0; i < 30; i++) { lines[i * 2] = 'B'; lines[i * 2 + 1] = '\n'; } lines[60] = 0;
	const char *texts[] = { "", "Lowercase and UPPERCASE.\nNEXT LINE", "A\tB `~\001 C\nEND", edge, exact, lines, "A\n\nB\n\nC", "EARLY\0INVISIBLE" };
	for (int i = 0; i < 4096; i++) background[i] = (i * 17 + 19) & 255;
	for (int i = 0; i < HU_FONTSIZE; i++) { glyphs[i] = (patch_t){ 1 + (i + HU_FONTSTART) % 7, i + HU_FONTSTART }; hu_font[i] = &glyphs[i]; }
	for (int group = 0; group < 8; group++)
		for (int sample = 0; sample < 64; sample++) {
			finaletext = texts[group]; finalecount = sample < 16 ? sample : (sample - 16) * 11 + 16;
			F_TextWrite(); uint64_t hash = 0;
			for (int i = 0; i < 320 * 200; i++) hash = (hash * 33 + framebuffer[i]) % 2147483647;
			printf("%d %u %llu\n", group, finalecount, (unsigned long long)hash);
		}
	return 0;
}
