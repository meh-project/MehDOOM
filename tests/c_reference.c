// Test-only oracle: compile the unmodified pinned C implementation separately.
// The game executable does not link any of these C engine routines.
#include <stdio.h>
#include <stdint.h>
#include <limits.h>
#include "../reference/chocolate-doom/src/m_fixed.c"
#include "../reference/chocolate-doom/src/tables.c"
#include "../reference/chocolate-doom/src/doom/m_random.c"

int main(void)
{
	int32_t samples[] = {0, 1, -1, 32768, -32768, 65536, -65536,
		131072, -131072, INT_MAX, INT_MIN, 0x12345678, -0x12345678};
	for (unsigned i = 0; i < sizeof(samples) / sizeof(samples[0]); ++i)
		for (unsigned j = 0; j < sizeof(samples) / sizeof(samples[0]); ++j)
		{
			int32_t a = samples[i], b = samples[j];
			printf("M %d %d %d\n", a, b, FixedMul(a, b));
			// The original abs(INT_MIN) has undefined behaviour in C. Test the
			// explicit Meh minimum boundary separately, not against that UB.
			if (a != INT_MIN && b != INT_MIN)
				printf("D %d %d %d\n", a, b, FixedDiv(a, b));
		}
	for (unsigned i = 0; i < 10240; ++i) printf("S %u %d\n", i, finesine[i]);
	for (unsigned i = 0; i < 4096; ++i) printf("T %u %d\n", i, finetangent[i]);
	for (unsigned i = 0; i < 2049; ++i) printf("A %u %u\n", i, tantoangle[i]);
	M_ClearRandom();
	for (unsigned i = 0; i < 512; ++i) printf("R %u %d\n", i, P_Random());
	for (unsigned gamma=0;gamma<5;gamma++)
		for (unsigned i=0;i<256;i++) printf("G %u %u %u\n",gamma,i,gammatable[gamma][i]&~3);
	return 0;
}
