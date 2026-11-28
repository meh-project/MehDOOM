#include "meh_bridge.h"

void windowOpen(char *name, int64_t width, int64_t height, bool focus, meh_ret_windowOpen *out)
{
	*out = (meh_ret_windowOpen){.f0 = 42};
}
