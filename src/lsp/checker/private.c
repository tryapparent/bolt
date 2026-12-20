// Private snapshot storage for the serial CPU event loop. Only the active
// mkdtemp directory can be removed. Never follow a link when removing it.
#include <dirent.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>
#include <string.h>

static char *bolt_snapshot_dir;

static void bolt_snapshot_remove(const char *dir) {
  DIR *d = opendir(dir);
  if (!d) return;
  struct dirent *entry;
  while ((entry = readdir(d))) {
    if (!strcmp(entry->d_name, ".") || !strcmp(entry->d_name, "..")) continue;
    size_t size = strlen(dir) + strlen(entry->d_name) + 2;
    char *file = malloc(size);
    snprintf(file, size, "%s/%s", dir, entry->d_name);
    struct stat st;
    if (!lstat(file, &st) && S_ISDIR(st.st_mode)) bolt_snapshot_remove(file);
    else unlink(file);
    free(file);
  }
  closedir(d);
  rmdir(dir);
}

static int bolt_snapshot_write(char *path, const char *data, size_t size) {
  const char *last = strrchr(path, '/');
  if (*path != '/' || strstr(path, "/../") || strstr(path, "/./") ||
      !strcmp(last, "/.") || !strcmp(last, "/..")) return 0;
  size_t len = strlen(bolt_snapshot_dir) + strlen(path) + 1;
  char *file = malloc(len);
  snprintf(file, len, "%s%s", bolt_snapshot_dir, path);
  int ok = 0;
  for (char *p = file + strlen(bolt_snapshot_dir) + 1; *p; ++p) {
    if (*p != '/') continue;
    *p = 0;
    struct stat st;
    if (mkdir(file, 0700) && (errno != EEXIST || lstat(file, &st) || !S_ISDIR(st.st_mode))) goto done;
    *p = '/';
  }
  int fd = open(file, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0600);
  if (fd < 0) goto done;
  while (size) {
    ssize_t n = write(fd, data, size);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) break;
    data += n;
    size -= n;
  }
  ok = !close(fd) && !size;
done:
  free(file);
  return ok;
}

Term bolt_snapshot_run(Env e, Term* f, IoWork* w) {
  uint64_t rn, pn, n;
  char *root = io_cstr(e, f[0], &rn);
  char *path = io_cstr(e, f[1], &pn);
  char *data = io_cstr(e, f[2], &n);
  const char *out = "";
  if (!rn && !bolt_snapshot_dir) {
    const char *tmp = getenv("TMPDIR");
    if (!tmp || *tmp != '/') tmp = "/tmp";
    // The compiler resolves paths before reporting them. Use the same
    // canonical prefix so the overlay can strip it from diagnostics.
    char *parent = realpath(tmp, NULL);
    if (parent) {
      const char *slash = !strcmp(parent, "/") ? "" : "/";
      size_t len = strlen(parent) + 32;
      char *dir = malloc(len);
      if (dir) {
        snprintf(dir, len, "%s%sbolt-snapshot-XXXXXX", parent, slash);
        if (mkdtemp(dir)) out = bolt_snapshot_dir = dir;
        else free(dir);
      }
      free(parent);
    }
  } else if (bolt_snapshot_dir && !strcmp(root, bolt_snapshot_dir)) {
    if (!pn) {
      bolt_snapshot_remove(bolt_snapshot_dir);
      free(bolt_snapshot_dir);
      bolt_snapshot_dir = NULL;
    } else if (strlen(path) == pn && bolt_snapshot_write(path, data, n)) out = "ok";
  }
  free(root); free(path); free(data);
  return io_str(e, (char *)out, strlen(out));
}
static void __attribute__((constructor)) bolt_snapshot_use(void) {
  io_eff(CID(bolt.snapshot), bolt_snapshot_run);
}
