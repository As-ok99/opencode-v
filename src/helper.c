#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <string.h>
#include <errno.h>
#include <alloca.h>

/* These macros are provided via compiler flags in lib/compile.sh */
#ifndef OT_BIN_DIR
#define OT_BIN_DIR "/data/data/com.termux/files/usr/lib/opencode-v/bin"
#endif
#ifndef OT_LIB_DIR
#define OT_LIB_DIR "/data/data/com.termux/files/usr/lib/opencode-v/lib"
#endif
#ifndef OT_PREFIX
#define OT_PREFIX "/data/data/com.termux/files/usr"
#endif
#ifndef OT_VARIANT_MUSL
#define OT_VARIANT_MUSL 0
#endif

/* Target binary path */
#define TARGET_BIN OT_BIN_DIR "/opencode"
/* Base directory for runtime scripts ($PREFIX/lib/opencode-v) */
#define SCRIPT_BASE OT_BIN_DIR "/.."
/* Shell used to run the helper scripts (never the glibc/musl binary) */
#define SHELL_PATH OT_PREFIX "/bin/bash"
/* Path buffer size shared by every snprintf below */
#define PATH_MAX_LEN 512

/* Termux injects loader variables (termux-exec) that crash glibc/musl
 * binaries. They must be cleared before execve. */
static void sanitize_env(void) {
    unsetenv("LD_PRELOAD");
    unsetenv("LD_LIBRARY_PATH");
    unsetenv("LD_AUDIT");
    unsetenv("LD_DEBUG");
    unsetenv("LD_DEBUG_OUTPUT");
    unsetenv("LD_BIND_NOW");
    unsetenv("LD_PROFILE");
    unsetenv("LD_ASSUME_KERNEL");
    unsetenv("GLIBC_TUNABLES");
}

/* Runtime variant detection: musl linker present and usable, else glibc. */
static int is_musl_variant(void) {
    char path[PATH_MAX_LEN];

    snprintf(path, sizeof(path), "%s/lib/ld-musl-aarch64.so.1", OT_PREFIX);
    if (access(path, X_OK) == 0) {
        return 1;
    }

    snprintf(path, sizeof(path), "%s/lib/libc.musl-aarch64.so.1", OT_PREFIX);
    return (access(path, F_OK) == 0) ? 1 : 0;
}

/* Run a helper script (doctor/migrate) through Termux bash. */
static int run_script(const char *script_path, int argc, char *argv[], int first_arg) {
    char *bash_path = SHELL_PATH;
    char **new_argv = (char **)alloca((size_t)(argc - first_arg + 3) * sizeof(char *));
    int i;
    int j = 0;

    if (new_argv == NULL) {
        fprintf(stderr, "Error: stack allocation failed\n");
        return 1;
    }

    new_argv[j++] = bash_path;
    new_argv[j++] = (char *)script_path;
    for (i = first_arg; i < argc; i++) {
        new_argv[j++] = argv[i];
    }
    new_argv[j] = NULL;

    sanitize_env();
    setenv("SSL_CERT_FILE", OT_PREFIX "/etc/tls/cert.pem", 1);

    execv(bash_path, new_argv);
    fprintf(stderr, "Error: Failed to execute %s: %s\n", script_path, strerror(errno));
    return 127;
}

int main(int argc, char *argv[]) {
    /* Handle custom subcommands before execve */
    if (argc > 1 && strcmp(argv[1], "doctor") == 0) {
        char script[PATH_MAX_LEN];
        snprintf(script, sizeof(script), "%s/doctor.sh", SCRIPT_BASE);
        return run_script(script, argc, argv, 2);
    }

    if (argc > 1 && strcmp(argv[1], "migrate") == 0) {
        char script[PATH_MAX_LEN];
        snprintf(script, sizeof(script), "%s/lib/migrate.sh", SCRIPT_BASE);
        return run_script(script, argc, argv, 2);
    }

    /* ========================================================================
     * SANITIZE ENVIRONMENT - Critical for Android/Bionic compatibility
     * ======================================================================== */
    sanitize_env();

    /* ========================================================================
     * SET ENVIRONMENT COMPATIBLE WITH VARIANT
     * ======================================================================== */
    int is_musl = is_musl_variant();
    char ld_path[PATH_MAX_LEN];
    char lib_path[PATH_MAX_LEN];
    char ld_library_path[PATH_MAX_LEN * 2];

    if (is_musl) {
        snprintf(ld_path, sizeof(ld_path), "%s/lib/ld-musl-aarch64.so.1", OT_PREFIX);
        snprintf(lib_path, sizeof(lib_path), "%s/lib", OT_PREFIX);
    } else {
        snprintf(ld_path, sizeof(ld_path), "%s/glibc/lib/ld-linux-aarch64.so.1", OT_PREFIX);
        snprintf(lib_path, sizeof(lib_path), "%s/glibc/lib", OT_PREFIX);
    }

    snprintf(ld_library_path, sizeof(ld_library_path), "%s:%s:%s",
             OT_LIB_DIR, OT_BIN_DIR, lib_path);
    setenv("LD_LIBRARY_PATH", ld_library_path, 1);
    setenv("TERM", "xterm-256color", 1);
    setenv("COLORTERM", "truecolor", 1);
    setenv("SSL_CERT_FILE", OT_PREFIX "/etc/tls/cert.pem", 1);

    /* Disable file watcher for serve subcommand stability on Android */
    setenv("OPENCODE_DISABLE_FILEWATCHER", "1", 1);

    if (getenv("LANG") == NULL) {
        setenv("LANG", "C.UTF-8", 1);
    }

    /* Fail with a readable message when the payload is missing/corrupt. */
    if (access(TARGET_BIN, X_OK) != 0) {
        fprintf(stderr, "Error: %s is missing or not executable: %s\n",
                TARGET_BIN, strerror(errno));
        fprintf(stderr, "Reinstall with ./install.sh to restore it.\n");
        return 127;
    }
    if (access(ld_path, X_OK) != 0) {
        fprintf(stderr, "Error: dynamic linker not found: %s\n", ld_path);
        fprintf(stderr, "Install the glibc layer: pkg install glibc-repo glibc\n");
        return 127;
    }

    /* ========================================================================
     * EXEC TARGET DIRECTLY (argv passthrough)
     * The payload was patched by lib/download.sh (patchelf): its PT_INTERP
     * points at the Termux loader and RPATH finds the glibc libs. So we can
     * execve it like a normal binary. This matters because exec'ing the
     * loader directly would leave /proc/self/exe pointing at the loader, and
     * opencode re-spawns its background server from process.execPath —
     * spawning [loader, "serve"] fails with exit 127.
     * ======================================================================== */
    char **new_argv = (char **)alloca((size_t)(argc + 1) * sizeof(char *));
    if (new_argv == NULL) {
        fprintf(stderr, "Error: stack allocation failed\n");
        return 1;
    }

    for (int i = 0; i < argc; i++) {
        new_argv[i] = argv[i];
    }
    new_argv[argc] = NULL;

    execv(TARGET_BIN, new_argv);

    /* If execv returns, it means an error occurred */
    fprintf(stderr, "Error: Failed to execute %s: %s\n", TARGET_BIN, strerror(errno));
    return 127;
}
