// Standalone packaging check. Never linked into the app.
#include <ctype.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static unsigned char *data;
static size_t length;
static int word(unsigned char c) { return isalnum(c) || c == '_'; }

enum category {
    ACCOUNT, HOME_DIR, USER_PATH, BUILD, ENV_DIR, TOOLCHAIN, LOCAL, URL_PATH,
    MARKER, CATEGORY_COUNT
};
static const char *const labels[CATEGORY_COUNT] = {
    "account name", "home directory", "user-specific path",
    "absolute project or build reference", "local build directory",
    "nonstandard developer or SDK path", "local filesystem path",
    "local file URL", "checkout path or supplied private marker"
};
static int found[CATEGORY_COUNT];

// Recognize canonical Apple installations only. Require a component boundary
// after the root, and reject traversal, even inside a standard SDK path.
static int apple(const unsigned char *p, size_t n) {
    const char *roots[] = {
        "/Library/Developer/CommandLineTools",
        "/Applications/Xcode.app/Contents/Developer",
        "/Applications/Xcode-beta.app/Contents/Developer", NULL
    };
    for (int k = 0; roots[k]; ++k) {
        size_t r = strlen(roots[k]);
        if (n < r || memcmp(p, roots[k], r)) continue;
        if (n == r || (n == r+1 && p[r] == '/')) return 1;
        if (p[r] != '/') continue;
        for (size_t i = r; i+2 < n; ++i)
            if (!memcmp(p+i, "/..", 3) && (i+3 == n || p[i+3] == '/')) return 0;
        const char *parts[] = {"/SDKs", "/usr", "/Library", "/Platforms",
                               "/Toolchains", "/Developer", "/System", NULL};
        for (int j = 0; parts[j]; ++j) {
            size_t m = strlen(parts[j]);
            if (n-r >= m && !memcmp(p+r, parts[j], m) &&
                (n-r == m || p[r+m] == '/')) return 1;
        }
    }
    return 0;
}

static size_t end_of_text(size_t i) {
    while (i < length && data[i] >= 32 && data[i] != 127) ++i;
    return i;
}

static int standard_at(size_t i) {
    // A nested copy under an arbitrary mount is not a system installation.
    size_t start = i;
    while (start && data[start-1] > 32 && data[start-1] < 127 &&
           !strchr("=:(\"'", data[start-1])) --start;
    if (memchr(data+start, '/', i-start) &&
        !(i >= 7 && !memcmp(data+i-7, "file://", 7))) return 0;
    return apple(data+i, end_of_text(i)-i);
}

// Search whole files, including symbol tables and all architecture slices.
// Report only the kind of match, never the matched private string.
static void reject(const char *s, int token, enum category kind) {
    if (!s || !*s) return;
    size_t n = strlen(s);
    if (n > length) return;
    for (size_t i = 0; i <= length - n; ++i) {
        if (tolower(data[i]) != tolower((unsigned char)s[0])) continue;
        if (token && ((i && word(data[i-1])) ||
                      (i+n < length && word(data[i+n])))) continue;
        size_t j = 1;
        while (j < n && tolower(data[i+j]) == tolower((unsigned char)s[j])) ++j;
        if (j == n) {
            if (kind == TOOLCHAIN && standard_at(i)) continue;
            if (kind == URL_PATH && standard_at(i + 7)) continue;
            found[kind] = 1;
            return;
        }
    }
}

// Also catch absolute build paths rooted in custom mounts or CI directories.
// Relative remapped names such as ./Sources/Module/File.swift are allowed.
static void build_paths(void) {
    const char *markers[] = {"/Sources/", "/Tests/", "/Intermediates.noindex/",
        "/ModuleCache.noindex/", "/Objects-normal/", "/Build/Products/",
        ".swiftmodule", ".swiftinterface", ".swift", ".o", ".c", ".h", NULL};
    for (size_t i = 0; i < length; ) {
        if (data[i] != '/' || (i && data[i-1] >= 32 && data[i-1] <= 126 &&
                              !strchr(" =:(", data[i-1]))) { ++i; continue; }
        // file:///path starts at the third slash. Separate successive
        // paths in a compiler command without splitting folder names.
        if (length-i >= 3 && !memcmp(data+i, "///", 3)) i += 2;
        size_t end = i+1;
        while (end < length && data[end] >= 32 && data[end] != 127) {
            if (data[end] == '/' && strchr(" =:(", data[end-1])) break;
            ++end;
        }
        int standard = apple(data+i, end-i);
        for (size_t j = i; j < end; ++j) {
            if (data[j] != '/' && data[j] != '.') continue;
            for (int k = 0; markers[k]; ++k) {
                const char *m = markers[k];
                // SDK headers and modules are legitimate. Project directory
                // markers still apply even below a recognized developer root.
                if (standard && (!strcmp(m, ".h") || !strcmp(m, ".swiftmodule") ||
                                 !strcmp(m, ".swiftinterface"))) continue;
                size_t n = strlen(m);
                if (n <= end-j && (m[0] != '.' || end-j == n) && !memcmp(data+j,m,n)) {
                    found[BUILD] = 1;
                    return;
                }
            }
        }
        i = end;
    }
}

static void scan(int argc, char **argv) {
    build_paths();
    const char *personal[] = {"/Users/", "/home/", "/var/folders/", NULL};
    const char *local[] = {"/Volumes/", "/private/", "/tmp/", "/opt/homebrew/", NULL};
    const char *build[] = {"/.build/", "/DerivedData/", "/SourcePackages/",
        "/build/Release/", "/.swiftpm/", "/Intermediates.noindex/",
        "/Objects-normal/", "/ModuleCache.noindex/", NULL};
    for (int i = 0; personal[i]; ++i) reject(personal[i], 0, USER_PATH);
    for (int i = 0; local[i]; ++i) reject(local[i], 0, LOCAL);
    for (int i = 0; build[i]; ++i) reject(build[i], 0, BUILD);
    reject("/Library/Developer/", 0, TOOLCHAIN);
    reject("/Applications/Xcode", 0, TOOLCHAIN);
    reject("file:///", 0, URL_PATH);
    const char *vars[] = {"HOME","TMPDIR","PWD","SWIFTPM_MODULECACHE_OVERRIDE",
                          "CLANG_MODULE_CACHE_PATH",NULL};
    for (int i = 0; vars[i]; ++i) {
        const char *v = getenv(vars[i]);
        if (v && v[0] == '/' && v[1]) reject(v, 0, i ? ENV_DIR : HOME_DIR);
    }
    const char *developer[] = {"DEVELOPER_DIR","SDKROOT",NULL};
    for (int i = 0; developer[i]; ++i) {
        const char *v = getenv(developer[i]);
        if (v && v[0] == '/' && v[1] && !apple((const unsigned char *)v, strlen(v)))
            reject(v, 0, TOOLCHAIN);
    }
    struct passwd *account = getpwuid(getuid());
    if (!account) { fputs("Cannot determine build account.\n", stderr); exit(2); }
    if (strlen(account->pw_dir) > 1) reject(account->pw_dir, 0, HOME_DIR);
    reject(account->pw_name, 1, ACCOUNT);
    reject(getenv("USER"), 1, ACCOUNT);
    reject(getenv("LOGNAME"), 1, ACCOUNT);
    for (int i = 2; i < argc; ++i)
        reject(argv[i], 0, MARKER);
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    FILE *f = fopen(argv[1], "rb");
    if (!f || fseek(f, 0, SEEK_END)) return 2;
    long size = ftell(f);
    if (size <= 0 || fseek(f, 0, SEEK_SET)) return 2;
    length = (size_t)size;
    data = malloc(length);
    if (!data || fread(data, 1, length, f) != length || fclose(f)) return 2;
    scan(argc, argv);
    // Check ASCII text encoded as UTF-16 or UTF-32 in either byte order.
    // Keep runs separate so adjacent binary data cannot hide a short login.
    for (size_t step = 2; step <= 4; step += 2) {
        for (size_t start = 0; start < step; ++start) {
            size_t out = 0;
            unsigned char *raw = data;
            data = malloc(length);
            if (!data) return 2;
            for (size_t i = start; i < length; i += step) {
                data[out++] = raw[i];
                for (size_t j = 1; j < step && i+j < length; ++j) {
                    if (raw[i+j]) { data[out++] = 0; break; }
                }
            }
            length = out;
            scan(argc, argv);
            free(data);
            data = raw;
            length = (size_t)size;
        }
    }
    free(data);
    int blocked = 0;
    for (int k = 0; k < CATEGORY_COUNT; ++k) {
        if (!found[k]) continue;
        if (!blocked) fputs("Release blocked. Privacy matches in executable:\n", stderr);
        fprintf(stderr, "  - %s\n", labels[k]);
        blocked = 1;
    }
    if (blocked) return 1;
    puts("Executable passed local path and account checks.");
    return 0;
}
