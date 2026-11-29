#include <stdint.h>

extern unsigned __int128 __udivmodti4(unsigned __int128 dividend,
	unsigned __int128 divisor, unsigned __int128 *remainder);

uint64_t divide(uint64_t value)
{
	unsigned __int128 remainder;
	return (uint64_t)__udivmodti4(value, 2, &remainder);
}
