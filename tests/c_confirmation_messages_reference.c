#include <stdio.h>
#include <ctype.h>
#include "d_englsh.h"
int main(void)
{
	char quicksave[160],quickload[160];snprintf(quicksave,sizeof quicksave,QSPROMPT,"NAMED GAME");snprintf(quickload,sizeof quickload,QLPROMPT,"NAMED GAME");
	const char *names[]={"NIGHTMARE","ENDGAME","QUICKSAVE","QUICKLOAD","QSAVESPOT","SAVEDEAD"},*messages[]={NIGHTMARE,ENDGAME,quicksave,quickload,QSAVESPOT,SAVEDEAD};
	for(int i=0;i<6;i++) {
		printf("%s\t",names[i]);for(const unsigned char *p=(const unsigned char *)messages[i];*p;p++)putchar(*p=='\n'?'|':toupper(*p));putchar('\n');
	}
	return 0;
}
