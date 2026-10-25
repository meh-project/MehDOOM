// Original mark placement/clearing with repeated wraparound and clear cycles.
#include <stdio.h>
#define AM_NUMMARKPOINTS 10
typedef struct { int x,y; } point_t;
static point_t markpoints[AM_NUMMARKPOINTS];
static int markpointnum,m_x,m_y,m_w=128,m_h=80;
#include "marks.inc"
int main(void)
{
	AM_clearMarks();
	for(int step=0;step<512;step++) {
		int clear=step%73==42;
		if(clear)AM_clearMarks();else{m_x=step*131-32768-m_w/2;m_y=step*73-16384-m_h/2;AM_addMark();}
		int count=0;for(int i=0;i<10;i++)if(markpoints[i].x!=-1)count++;
		printf("%d %d %d %d",step,clear,markpointnum,count);
		for(int i=0;i<10;i++)printf(" %d %d",markpoints[i].x,markpoints[i].x==-1?0:markpoints[i].y);
		putchar('\n');
	}
	return 0;
}
