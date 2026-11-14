/* Force-included into every SimpleGraphic translation unit on Linux.
 * Upstream is only compiled with MSVC, whose headers pull these in
 * implicitly; this keeps the upstream sources unmodified. */
#ifndef POB_SG_LINUX_COMPAT_H
#define POB_SG_LINUX_COMPAT_H

#include <stddef.h>
#include <string.h>
#include <unistd.h>

/* LUA_BUILD_AS_DLL makes lua.h use __declspec(dllexport). */
#define __declspec(x) __attribute__((visibility("default")))

#ifdef __cplusplus
#include <chrono>
#include <cstring>
#include <thread>

inline void Sleep(unsigned int milliseconds)
{
    std::this_thread::sleep_for(std::chrono::milliseconds(milliseconds));
}
#endif

#endif
