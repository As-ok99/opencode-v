#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <string.h>
#include <errno.h>

/* These macros are provided via compiler flags in compile.sh */
#ifndef OT_BIN_DIR
#define OT_BIN_DIR "/data/data/com.termux/files/usr/lib/opencode-v/bin"
#endif
#ifndef OT_LIB_DIR
#define OT_LIB_DIR "/data/data/com.termux/files/usr/lib/opencode-v/lib"
#endif
#ifndef OT_PREFIX
#define OT_PREFIX "/data/data/com.termux/files/usr"
#endif

int main(int argc, char *argv[]) {
    const char *target_bin = OT_BIN_DIR "/opencode";
    const char *ld_path = OT_PREFIX "/glibc/lib/ld-linux-aarch64.so.1";

    /* Handle custom subcommands before execve */
    if (argc > 1) {
        if (strcmp(argv[1], "doctor") == 0) {
            /* Run doctor script with bash directly (not through dynamic linker) */
            char *doctor_script = OT_BIN_DIR "/../doctor.sh";
            char *bash_path = "/data/data/com.termux/files/usr/bin/bash";
            char *new_argv[3];
            new_argv[0] = bash_path;
            new_argv[1] = doctor_script;
            new_argv[2] = NULL;

            /* Sanitize environment for doctor script */
            unsetenv("LD_PRELOAD");
            unsetenv("LD_LIBRARY_PATH");
            unsetenv("LD_AUDIT");
            unsetenv("LD_DEBUG");
            unsetenv("LD_DEBUG_OUTPUT");
            unsetenv("LD_BIND_NOW");
            unsetenv("LD_PROFILE");
            unsetenv("LD_ASSUME_KERNEL");
            unsetenv("GLIBC_TUNABLES");

            setenv("SSL_CERT_FILE", OT_PREFIX "/etc/tls/cert.pem", 1);

            execv(bash_path, new_argv);
            fprintf(stderr, "Error: Failed to execute doctor: %s\n", strerror(errno));
            return 127;
        }
    }

    /* ========================================================================
     * SANITIZE ENVIRONMENT - Critical for Android/Bionic compatibility
     * ========================================================================
     * Termux injects libraries via LD_PRELOAD (termux-exec) which will crash
     * glibc/musl binaries. We must clear these before execve.
     * ======================================================================== */
    unsetenv("LD_PRELOAD");
    unsetenv("LD_LIBRARY_PATH");
    unsetenv("LD_AUDIT");
    unsetenv("LD_DEBUG");
    unsetenv("LD_DEBUG_OUTPUT");
    unsetenv("LD_BIND_NOW");
    unsetenv("LD_PROFILE");
    unsetenv("LD_ASSUME_KERNEL");
    unsetenv("GLIBC_TUNABLES");

    /* ========================================================================
     * SET GLIBC-COMPATIBLE ENVIRONMENT
     * ======================================================================== */
    setenv("LD_LIBRARY_PATH", OT_LIB_DIR ":" OT_BIN_DIR ":" OT_PREFIX "/glibc/lib", 1);
    setenv("TERM", "xterm-256color", 1);
    setenv("COLORTERM", "truecolor", 1);
    setenv("SSL_CERT_FILE", OT_PREFIX "/etc/tls/cert.pem", 1);

    /* Disable file watcher for serve subcommand stability on Android */
    setenv("OPENCODE_DISABLE_FILEWATCHER", "1", 1);

    if (getenv("LANG") == NULL) {
        setenv("LANG", "C.UTF-8", 1);
    }

    /* ========================================================================
     * PREPARE ARGUMENTS FOR DYNAMIC LINKER
     * [0]ld.so, [1]target_bin, [2...argc]original_args, [argc+1]NULL
     * ======================================================================== */
    char **new_argv = (char **)alloca((argc + 2) * sizeof(char *));
    if (new_argv == NULL) {
        fprintf(stderr, "Error: stack allocation failed\n");
        return 1;
    }

    new_argv[0] = (char *)ld_path;
    new_argv[1] = (char *)target_bin;

    for (int i = 1; i < argc; i++) {
        new_argv[i + 1] = argv[i];
    }
    new_argv[argc + 1] = NULL;

    /* ========================================================================
     * EXECUTE USING GLIBC DYNAMIC LINKER
     * ======================================================================== */
    execv(ld_path, new_argv);

    /* If execv returns, it means an error occurred */
    fprintf(stderr, "Error: Failed to execute %s: %s\n", target_bin, strerror(errno));
    return 127;
}