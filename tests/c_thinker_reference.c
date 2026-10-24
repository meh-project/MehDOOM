// Ordered callbacks and lazy removal using unmodified pinned p_tick.c routines.
#include <stdio.h>
#include <string.h>
typedef struct thinker_s thinker_t;
typedef void (*actionf_v)(void);
struct thinker_s { thinker_t *prev,*next; union { actionf_v acv; void (*acp1)(thinker_t *); } function; int id; };
static thinker_t thinkercap,nodes[5];
static int first,events[5],eventcount;
static void Z_Free(void *object) { (void)object; }
#include "thinker-reference.inc"
static void callback(thinker_t *node) {
	if(!first)return; events[eventcount++]=node->id;
	if(node->id==3)P_RemoveThinker(node);
	if(node->id==4)P_RemoveThinker(&nodes[4]);
}
static void printlist(void) {
	int count=0;for(thinker_t *p=thinkercap.next;p!=&thinkercap;p=p->next)count++;
	printf(" %d",count);for(thinker_t *p=thinkercap.next;p!=&thinkercap;p=p->next)printf(" %d",p->id);
}
static void permutation(int *order,int at) {
	if(at<5) { for(int i=at;i<5;i++) { int swap=order[at];order[at]=order[i];order[i]=swap;permutation(order,at+1);swap=order[at];order[at]=order[i];order[i]=swap; } return; }
	P_InitThinkers();memset(nodes,0,sizeof(nodes));eventcount=0;first=1;
	for(int i=0;i<5;i++){nodes[i].id=i+1;nodes[i].function.acp1=callback;}
	for(int i=0;i<5;i++){printf("%s%d",i?" ":"",order[i]);P_AddThinker(&nodes[order[i]-1]);}
	P_RunThinkers();printf(" %d",eventcount);for(int i=0;i<eventcount;i++)printf(" %d",events[i]);printlist();
	first=0;P_RunThinkers();printlist();putchar('\n');
}
int main(void) { int order[]={1,2,3,4,5};permutation(order,0);return 0; }
