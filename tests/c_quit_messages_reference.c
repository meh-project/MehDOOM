#include <stdio.h>
#include <ctype.h>
#include <stdbool.h>
#include "d_englsh.h"
#define NUM_QUITMESSAGES 8
#define DEH_String(x) (x)
#define DEH_snprintf snprintf
enum { doom,doom2 };
static int logical_gamemission,gametic;
static char endstring[160];
static void M_QuitResponse(int key) {}
static void M_StartMessage(const char *message,void (*response)(int),bool input) {}
#include "endmessages.inc"
#include "selectmessage.inc"
int main(void)
{
	for(int game=0;game<2;game++)for(int tic=0;tic<128;tic++) {
		logical_gamemission=game;gametic=tic;M_QuitDOOM(0);printf("%d\t%d\t",game,tic);
		for(const unsigned char *p=(unsigned char *)endstring;*p;p++)putchar(*p=='\n'?'|':toupper(*p));
		putchar('\n');
	}
	return 0;
}
