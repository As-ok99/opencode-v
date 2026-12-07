#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>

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

/* Target binary path */
#define TARGET_BIN OT_BIN_DIR "/opencode"
/* Base directory for scripts */
#define SCRIPT_BASE OT_BIN_DIR "/.."

/* Detect variant at runtime */
int is_musl_variant() {
    const char *prefix = OT_PREFIX;
    char path[256];

    /* Check if musl dynamic linker exists and works */
    snprintf(path, sizeof(path), "%s/lib/ld-musl-aarch64.so.1", prefix);
    if (access(path, F_OK) == 0) {
        if (access(path, X_OK) == 0) {
            return 1;
        }
    }

    /* Check for musl libc and verify dynamic linker works */
    snprintf(path, sizeof(path), "%s/lib/libc.musl-aarch64.so.1", prefix);
    if (access(path, F_OK) == 0) {
        char ld_check_path[256];
        snprintf(ld_check_path, sizeof(ld_check_path), "%s/lib/ld-musl-aarch64.so.1", prefix);
        if (access(ld_check_path, X_OK) == 0) {
            return 1;
        }
    }
    return 0;
}

int main(int argc, char *argv[]) {
    /* Determine variant at runtime */
    int is_musl = is_musl_variant();

    char ld_path[256];
    char lib_path[256];

    if (is_musl) {
        snprintf(ld_path, sizeof(ld_path), "%s/lib/ld-musl-aarch64.so.1", OT_PREFIX);
        snprintf(lib_path, sizeof(lib_path), "%s/lib", OT_PREFIX);
    } else {
        snprintf(ld_path, sizeof(ld_path), "%s/glibc/lib/ld-linux-aarch64.so.1", OT_PREFIX);
        snprintf(lib_path, sizeof(lib_path), "%s/glibc/lib", OT_PREFIX);
    }

    /* Handle custom subcommands before execve */
    if (argc > 1) {
        if (strcmp(argv[1], "doctor") == 0) {
            /* Run doctor script with bash directly (not through dynamic linker) */
            char doctor_script[256];
            snprintf(doctor_script, sizeof(doctor_script), "%s/doctor.sh", SCRIPT_BASE);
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
        else if (strcmp(argv[1], "migrate") == 0) {
            /* Run migrate script with bash directly (not through dynamic linker) */
            char migrate_script[256];
            snprintf(migrate_script, sizeof(migrate_script), "%s/lib/migrate.sh", SCRIPT_BASE);
            char *bash_path = "/data/data/com.termux/files/usr/bin/bash";
            char *new_argv[argc + 1];
            new_argv[0] = bash_path;
            new_argv[1] = migrate_script;
            for (int i = 2; i < argc; i++) {
                new_argv[i] = argv[i];
            }
            new_argv[argc] = NULL;

            /* Sanitize environment for migrate script */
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
            fprintf(stderr, "Error: Failed to execute migrate: %s\n", strerror(errno));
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
     * SET ENVIRONMENT COMPATIBLE WITH VARIANT
     * ======================================================================== */
    /* Use already declared ld_path and lib_path from lines 51-52 */
    if (is_musl) {
        snprintf(ld_path, sizeof(ld_path), "%s/lib/ld-musl-aarch64.so.1", OT_PREFIX);
        snprintf(lib_path, sizeof(lib_path), "%s/lib", OT_PREFIX);
    } else {
        snprintf(ld_path, sizeof(ld_path), "%s/glibc/lib/ld-linux-aarch64.so.1", OT_PREFIX);
        snprintf(lib_path, sizeof(lib_path), "%s/glibc/lib", OT_PREFIX);
    }

    char ld_library_path[512];
    snprintf(ld_library_path, sizeof(ld_library_path), "%s:%s:%s", OT_LIB_DIR, OT_BIN_DIR, lib_path);
    setenv("LD_LIBRARY_PATH", ld_library_path, 1);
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

    new_argv[0] = ld_path;
    new_argv[1] = (char *)OT_BIN_DIR "/opencode";

    for (int i = 1; i < argc; i++) {
        new_argv[i + 1] = argv[i];
    }
    new_argv[argc + 1] = NULL;

    /* ========================================================================
     * EXECUTE USING DYNAMIC LINKER (glibc or musl)
     * ======================================================================== */
    execv(ld_path, new_argv);

    /* If execv returns, it means an error occurred */
    fprintf(stderr, "Error: Failed to execute %s: %s\n", OT_BIN_DIR "/opencode", strerror(errno));
    return 127;
}