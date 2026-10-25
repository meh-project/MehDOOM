// Observe the actual pinned sprite sort, including equal-scale order.
#include <stdio.h>
#include <stdint.h>
#include <limits.h>
typedef int32_t fixed_t;
typedef struct vissprite_s {
	struct vissprite_s *next,*prev;
	fixed_t scale;
	int index;
} vissprite_t;
static vissprite_t vissprites[512],*vissprite_p,vsprsortedhead;
#include "sprite-order.inc"
int main(void)
{
	const int counts[]={0,1,2,3,7,16,128,512};
	uint32_t random=0x532cd17u;
	for(int sample=0;sample<320;sample++) {
		int count=counts[sample%8]; printf("%d %d",sample,count);
		for(int i=0;i<count;i++) {
			random=random*1664525u+1013904223u;
			int scale=(int)(random%9);
			switch(sample/8%5) {
				case 0: scale=i; break;
				case 1: scale=count-i; break;
				case 2: scale=17; break;
				case 3: scale=(int)(random&INT_MAX); break;
			}
			vissprites[i].scale=scale; vissprites[i].index=i; printf(" %d",scale);
		}
		vissprite_p=vissprites+count; R_SortVisSprites();
		vissprite_t *sprite=vsprsortedhead.next;
		for(int i=0;i<count;i++,sprite=sprite->next) printf(" %d",sprite->index);
		putchar('\n');
	}
	return 0;
}
