#include "meh_bridge.h"
#include <stdint.h>
bool NativeInterfaceCheck(meh_interface value,void *owner)
{
	return value.data==owner && (uintptr_t)value.itab>=4096;
}
