// Run the actual quit response, replacing platform services with observations.
#include <stdio.h>
enum { sfx_pldeth,sfx_dmpain,sfx_popain,sfx_slop,sfx_telept,sfx_posit1,
	sfx_posit3,sfx_sgtatk,sfx_vilact,sfx_getpow,sfx_boscub,sfx_skeswg,
	sfx_kntdth,sfx_bspact };
static const char *names[]={"PLDETH","DMPAIN","POPAIN","SLOP","TELEPT",
	"POSIT1","POSIT3","SGTATK","VILACT","GETPOW","BOSCUB","SKESWG","KNTDTH","BSPACT"};
enum { commercial=1 };
static int gametic,gamemode,netgame,key_menu_confirm=1;
static int selected,delay,exited;
static void S_StartSound(void *origin,int sound) { selected=sound; }
static void I_WaitVBL(int count) { delay=(count*1000)/70; }
static void I_Quit(void) { exited=1; }
#include "quit.inc"
int main(void)
{
	for(int mode=0;mode<2;mode++)for(int tic=0;tic<128;tic++)for(int accept=0;accept<2;accept++) {
		gamemode=mode;gametic=tic;selected=-1;delay=0;exited=0;
		M_QuitResponse(accept);
		printf("%d %d %d %s %d %d\n",mode,tic,accept,selected<0?"-":names[selected],delay,exited);
	}
	return 0;
}
