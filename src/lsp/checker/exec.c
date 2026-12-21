// bendcheck.exec: runs `bend <path> <flag>` (the flag argv.bend's, always
// --check-only) and answers a tag (how the run went, below), then everything
// it printed. --check-only checks the file and its imports and never runs
// main: a language server must not execute the file being edited. The child
// gets /dev/null for stdin and a pipe for stdout and stderr, so it cannot
// touch the server's own stdio, which is the protocol.
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <crt_externs.h>
#include <mach-o/dyld.h>
#include <stdint.h>
#endif

static int bolt_has_node_flag(const char* opts, const char* flag) {
  if (opts == NULL) return 0;
  size_t flen = strlen(flag);
  const char* p = opts;
  while ((p = strstr(p, flag)) != NULL) {
    int left_ok = (p == opts || p[-1] == ' ' || p[-1] == '\t');
    char after = p[flen];
    int right_ok = (after == '\0' || after == '=' || after == ' ' || after == '\t');
    if (left_ok && right_ok) return 1;
    p += flen;
  }
  return 0;
}

static void bolt_apply_heap_env(const char* heap) {
  if (heap == NULL || heap[0] == '\0' || strcmp(heap, "-") == 0 || strcmp(heap, "0") == 0) {
    return;
  }
  setenv("BOLT_HEAP_MIB", heap, 1);
  const char* prev = getenv("NODE_OPTIONS");
  int need_heap = !bolt_has_node_flag(prev, "--max-old-space-size");
  int need_stack = !bolt_has_node_flag(prev, "--stack-size");
  if (!need_heap && !need_stack) return;
  size_t plen = prev != NULL ? strlen(prev) : 0;
  size_t cap = plen + strlen(heap) + 64;
  char* next = malloc(cap);
  if (next == NULL) return;
  size_t pos = 0;
  if (plen > 0) {
    memcpy(next, prev, plen);
    pos = plen;
  }
  if (need_heap) {
    pos += (size_t)snprintf(next + pos, cap - pos, "%s--max-old-space-size=%s",
                            pos > 0 ? " " : "", heap);
  }
  if (need_stack) {
    pos += (size_t)snprintf(next + pos, cap - pos, "%s--stack-size=8192",
                            pos > 0 ? " " : "");
  }
  setenv("NODE_OPTIONS", next, 1);
  free(next);
}

Term bendcheck_exec_run(Env e, Term* f, IoWork* w) {
  uint64_t n = 0;
  char* path = io_cstr(e, f[0], &n);
  uint64_t fn = 0;
  char* flag = io_cstr(e, f[1], &fn);
  uint64_t cn = 0, ln = 0, hn = 0;
  char* compiler = io_cstr(e, f[2], &cn);
  char* lib = io_cstr(e, f[3], &ln);
  char* heap = io_cstr(e, f[4], &hn);
  // buf[0] is the tag: '0' success, 'r' nonzero exit, 's' killed by a
  // signal, 'x' could not be run (no pipe, no fork, or exit 127,
  // which the child exits with when exec fails)
  char tag = 'x';
  size_t len = 1;
  size_t cap = 4096;
  char* buf = malloc(cap);
  int fds[2];
  if (pipe(fds) == 0) {
    pid_t pid = fork();
    if (pid == 0) {
      int nul = open("/dev/null", O_RDONLY);
      dup2(nul, 0);
      dup2(fds[1], 1);
      dup2(fds[1], 2);
      close(fds[0]);
      close(fds[1]);
      if (strcmp(lib, "-") != 0 && setenv("BEND_LIB", lib, 1) != 0) _exit(127);
      bolt_apply_heap_env(heap);
      const char* exe = strcmp(compiler, "-") == 0 ? "bend" : compiler;
      execlp(exe, exe, path, flag, (char*)NULL);
      _exit(127);
    }
    close(fds[1]);
    ssize_t got;
    while ((got = read(fds[0], buf + len, cap - len)) > 0) {
      len += (size_t)got;
      if (len == cap) {
        cap *= 2;
        buf = realloc(buf, cap);
      }
    }
    close(fds[0]);
    if (pid > 0) {
      int status = 0;
      pid_t done;
      while ((done = waitpid(pid, &status, 0)) < 0 && errno == EINTR) {
      }
      if (done == pid) {
        if (WIFEXITED(status) && WEXITSTATUS(status) != 127) {
          tag = WEXITSTATUS(status) == 0 ? '0' : 'r';
        } else if (WIFSIGNALED(status)) {
          tag = 's';
        }
      }
    }
  }
  free(path);
  free(flag);
  free(compiler);
  free(lib);
  free(heap);
  buf[0] = tag;
  Term s = io_str(e, buf, len);
  free(buf);
  return s;
}

static void __attribute__((constructor)) bendcheck_exec_use(void) {
  io_eff(CID(bendcheck.exec), bendcheck_exec_run);
}

// `bolt lsp` with no `--gpu` is `--gpu off`. The runtime chooses the device
// in main, from the options between `+RTS` and `-RTS` (or to the end of the
// line when `-RTS` is left off) and from the environment's BENDRTS, and
// takes the bracket out of the line (bend 2.0.38). So this runs first and
// starts the same binary with `+RTS --gpu off -RTS` in front. A `--gpu` in a
// bracket or in BENDRTS (`--gpu on`, `--gpu 4GB`) is left as written. A
// `--RTS` ends option reading: what follows reaches the program.
#if defined(__linux__) || defined(__APPLE__)
static int bolt_lsp_bare(int argc, char** argv) {
  int gpu = 0;
  int rts = 0;
  const char* cmd = NULL;
  const char* env = getenv("BENDRTS");
  if (env != NULL && strstr(env, "--gpu") != NULL) {
    gpu = 1;
  }
  for (int i = 1; i < argc; i++) {
    const char* a = argv[i];
    if (rts) {
      if (strcmp(a, "-RTS") == 0) {
        rts = 0;
      } else if (strcmp(a, "--threads") == 0 || strcmp(a, "--gpu") == 0) {
        if (strcmp(a, "--gpu") == 0) {
          gpu = 1;
        }
        if (i + 1 < argc) {
          i++;
        }
      }
      continue;
    }
    if (strcmp(a, "--RTS") == 0) {
      if (cmd == NULL && i + 1 < argc) {
        cmd = argv[i + 1];
      }
      break;
    }
    if (strcmp(a, "+RTS") == 0) {
      rts = 1;
      continue;
    }
    if (strcmp(a, "--") == 0) {
      if (cmd == NULL && i + 1 < argc) {
        cmd = argv[i + 1];
      }
      break;
    }
    if (strcmp(a, "--help") == 0) {
      continue;
    }
    if (cmd == NULL) {
      cmd = a;
    }
  }
  return cmd != NULL && (strcmp(cmd, "lsp") == 0 || strcmp(cmd, "prove") == 0) && !gpu;
}

static void bolt_exec_gpu_off(const char* exe, int argc, char** argv) {
  char** next = malloc((size_t)(argc + 5) * sizeof(char*));
  if (next == NULL) {
    return;
  }
  next[0] = (char*)exe;
  next[1] = "+RTS";
  next[2] = "--gpu";
  next[3] = "off";
  next[4] = "-RTS";
  for (int i = 1; i < argc; i++) {
    next[i + 4] = argv[i];
  }
  next[argc + 4] = NULL;
  execv(exe, next);
  free(next);
}

static void bolt_lsp_cpu(void) {
#if defined(__linux__)
  int fd = open("/proc/self/cmdline", O_RDONLY);
  if (fd < 0) {
    return;
  }
  size_t cap = 4096;
  size_t len = 0;
  char* buf = malloc(cap);
  if (buf == NULL) {
    close(fd);
    return;
  }
  for (;;) {
    ssize_t n = read(fd, buf + len, cap - len);
    if (n < 0) {
      free(buf);
      close(fd);
      return;
    }
    if (n == 0) {
      break;
    }
    len += (size_t)n;
    if (len == cap) {
      cap *= 2;
      char* grown = realloc(buf, cap);
      if (grown == NULL) {
        free(buf);
        close(fd);
        return;
      }
      buf = grown;
    }
  }
  close(fd);
  if (len == 0 || buf[len - 1] != '\0') {
    free(buf);
    return;
  }
  int argc = 0;
  for (size_t i = 0; i < len; i++) {
    if (buf[i] == '\0') {
      argc++;
    }
  }
  char** argv = malloc((size_t)argc * sizeof(char*));
  if (argv == NULL) {
    free(buf);
    return;
  }
  int k = 0;
  argv[0] = buf;
  for (size_t i = 0; i < len && k < argc; i++) {
    if (buf[i] == '\0' && i + 1 < len) {
      argv[++k] = buf + i + 1;
    }
  }
  char exe[4096];
  ssize_t n = readlink("/proc/self/exe", exe, sizeof exe - 1);
  if (n > 0 && bolt_lsp_bare(argc, argv)) {
    exe[n] = '\0';
    bolt_exec_gpu_off(exe, argc, argv);
  }
  free(argv);
  free(buf);
#else
  int argc = *_NSGetArgc();
  char** argv = *_NSGetArgv();
  if (!bolt_lsp_bare(argc, argv)) {
    return;
  }
  char exe[4096];
  uint32_t sz = sizeof exe;
  if (_NSGetExecutablePath(exe, &sz) != 0) {
    return;
  }
  bolt_exec_gpu_off(exe, argc, argv);
#endif
}

static void __attribute__((constructor)) bolt_lsp_cpu_init(void) {
  bolt_lsp_cpu();
}
#endif
