#define _GNU_SOURCE
#include <libgen.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

extern int RunLuaFileAsWin(int argc, char **argv);

/* The application directory holds Launch.lua, the Lua modules and the
 * native libraries, so it has to be the working directory. */
static int enter_app_dir(void)
{
    char executable[PATH_MAX];
    ssize_t length = readlink("/proc/self/exe", executable, sizeof(executable) - 1);
    if (length <= 0) {
        perror("Path of Building 2: readlink /proc/self/exe");
        return 1;
    }
    executable[length] = '\0';
    if (chdir(dirname(executable)) != 0) {
        perror("Path of Building 2: chdir");
        return 1;
    }
    return 0;
}

/* The bundled OpenSSL only knows the certificate path of its build machine.
 * Distributions disagree on where the CA bundle lives, so point it at the
 * first one that exists unless the user already chose. */
static void find_ca_bundle(void)
{
    static const char *const candidates[] = {
        "/etc/ssl/certs/ca-certificates.crt",
        "/etc/pki/tls/certs/ca-bundle.crt",
        "/etc/ssl/ca-bundle.pem",
        "/etc/ssl/cert.pem",
    };
    if (getenv("SSL_CERT_FILE") || getenv("CURL_CA_BUNDLE")) {
        return;
    }
    for (size_t i = 0; i < sizeof(candidates) / sizeof(candidates[0]); i++) {
        if (access(candidates[i], R_OK) == 0) {
            setenv("SSL_CERT_FILE", candidates[i], 1);
            setenv("CURL_CA_BUNDLE", candidates[i], 1);
            return;
        }
    }
}

int main(int argc, char **argv)
{
    /* Module search paths are relative to the application directory; the
     * defaults compiled into LuaJIT point at the build machine. */
    if (setenv("POB_LINUX", "1", 1) != 0 ||
        setenv("LUA_PATH", "./?.lua;lua/?.lua;lua/?/init.lua", 1) != 0 ||
        setenv("LUA_CPATH", "./?.so", 1) != 0) {
        perror("Path of Building 2: setenv");
        return 1;
    }
    find_ca_bundle();
    if (enter_app_dir() != 0) {
        return 1;
    }
    if (argc > 1) {
        return RunLuaFileAsWin(argc - 1, argv + 1);
    }
    char *default_argv[] = { "Launch.lua" };
    return RunLuaFileAsWin(1, default_argv);
}
