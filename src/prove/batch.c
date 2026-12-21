// boltprove.batch: run a wave of `bend <path> --check-only` jobs concurrently
// up to `lanes` workers, propagating BOLT_HEAP_MIB and NODE_OPTIONS.
// Input `spec` holds NUL-separated triplets: path, compiler, lib.
// Output holds one NUL-separated result per job in input order, each starting
// with its exec status tag ('0', 'r', 's', 'x') followed by combined output.
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

static int boltprove_has_node_flag(const char* opts, const char* flag) {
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

static void boltprove_apply_heap_env(const char* heap) {
  if (heap == NULL || heap[0] == '\0' || strcmp(heap, "-") == 0 || strcmp(heap, "0") == 0) {
    return;
  }
  setenv("BOLT_HEAP_MIB", heap, 1);
  const char* prev = getenv("NODE_OPTIONS");
  int need_heap = !boltprove_has_node_flag(prev, "--max-old-space-size");
  int need_stack = !boltprove_has_node_flag(prev, "--stack-size");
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

typedef struct {
  const char* path;
  const char* compiler;
  const char* lib;
  pid_t pid;
  int fd;
  char tag;
  char* buf;
  size_t len;
  size_t cap;
} BoltProveJob;

static void boltprove_append(BoltProveJob* job, const char* data, size_t n) {
  if (n == 0) return;
  if (job->len + n > job->cap) {
    size_t ncap = job->cap ? job->cap : 1024;
    while (ncap < job->len + n) ncap *= 2;
    char* grown = realloc(job->buf, ncap);
    if (grown == NULL) return;
    job->buf = grown;
    job->cap = ncap;
  }
  for (size_t i = 0; i < n; i++) {
    job->buf[job->len + i] = data[i] == '\0' ? ' ' : data[i];
  }
  job->len += n;
}

static void boltprove_reap(BoltProveJob* job) {
  if (job->fd >= 0) {
    close(job->fd);
    job->fd = -1;
  }
  if (job->pid > 0) {
    int status = 0;
    pid_t done;
    while ((done = waitpid(job->pid, &status, 0)) < 0 && errno == EINTR) {
    }
    if (done == job->pid) {
      if (WIFEXITED(status) && WEXITSTATUS(status) != 127) {
        job->tag = WEXITSTATUS(status) == 0 ? '0' : 'r';
      } else if (WIFSIGNALED(status)) {
        job->tag = 's';
      }
    }
    job->pid = -1;
  }
}

Term boltprove_batch_run(Env e, Term* f, IoWork* w) {
  (void)w;
  uint64_t ln = 0, hn = 0, sn = 0;
  char* lanes_s = io_cstr(e, f[0], &ln);
  char* heap = io_cstr(e, f[1], &hn);
  char* spec = io_cstr(e, f[2], &sn);

  int max_lanes = atoi(lanes_s);
  if (max_lanes < 1) max_lanes = 1;

  if (sn == 0) {
    free(lanes_s);
    free(heap);
    free(spec);
    return io_str(e, "", 0);
  }

  size_t nfields = 1;
  for (size_t i = 0; i < (size_t)sn; i++) {
    if (spec[i] == '\0') nfields++;
  }
  char** fields = malloc(nfields * sizeof(char*));
  if (fields == NULL) {
    free(lanes_s);
    free(heap);
    free(spec);
    return io_str(e, "", 0);
  }
  size_t fi = 0;
  fields[fi++] = spec;
  for (size_t i = 0; i < (size_t)sn; i++) {
    if (spec[i] == '\0') {
      fields[fi++] = spec + i + 1;
    }
  }

  size_t njobs = nfields / 3;
  if (njobs == 0) {
    free(fields);
    free(lanes_s);
    free(heap);
    free(spec);
    return io_str(e, "", 0);
  }

  BoltProveJob* jobs = calloc(njobs, sizeof(BoltProveJob));
  struct pollfd* pfds = malloc(njobs * sizeof(struct pollfd));
  size_t* pmap = malloc(njobs * sizeof(size_t));
  if (jobs == NULL || pfds == NULL || pmap == NULL) {
    free(jobs);
    free(pfds);
    free(pmap);
    free(fields);
    free(lanes_s);
    free(heap);
    free(spec);
    return io_str(e, "", 0);
  }

  for (size_t j = 0; j < njobs; j++) {
    jobs[j].path = fields[3 * j];
    jobs[j].compiler = fields[3 * j + 1];
    jobs[j].lib = fields[3 * j + 2];
    jobs[j].pid = -1;
    jobs[j].fd = -1;
    jobs[j].tag = 'x';
  }

  size_t next = 0;
  int active = 0;
  char chunk[4096];

  while (next < njobs || active > 0) {
    while (next < njobs && active < max_lanes) {
      int fds[2];
      if (pipe(fds) != 0) {
        jobs[next].tag = 'x';
        next++;
        continue;
      }
      fcntl(fds[0], F_SETFD, FD_CLOEXEC);
      fcntl(fds[1], F_SETFD, FD_CLOEXEC);
      pid_t pid = fork();
      if (pid == 0) {
        int nul = open("/dev/null", O_RDONLY);
        if (nul >= 0) {
          dup2(nul, 0);
          if (nul > 2) close(nul);
        }
        dup2(fds[1], 1);
        dup2(fds[1], 2);
        close(fds[0]);
        close(fds[1]);
        if (strcmp(jobs[next].lib, "-") != 0 && setenv("BEND_LIB", jobs[next].lib, 1) != 0) {
          _exit(127);
        }
        boltprove_apply_heap_env(heap);
        const char* exe = strcmp(jobs[next].compiler, "-") == 0 ? "bend" : jobs[next].compiler;
        execlp(exe, exe, jobs[next].path, "--check-only", (char*)NULL);
        _exit(127);
      }
      close(fds[1]);
      if (pid < 0) {
        close(fds[0]);
        jobs[next].tag = 'x';
        next++;
        continue;
      }
      int fl = fcntl(fds[0], F_GETFL, 0);
      if (fl >= 0) fcntl(fds[0], F_SETFL, fl | O_NONBLOCK);
      jobs[next].pid = pid;
      jobs[next].fd = fds[0];
      active++;
      next++;
    }

    if (active == 0) break;

    nfds_t np = 0;
    for (size_t j = 0; j < next; j++) {
      if (jobs[j].fd >= 0) {
        pfds[np].fd = jobs[j].fd;
        pfds[np].events = POLLIN;
        pfds[np].revents = 0;
        pmap[np] = j;
        np++;
      }
    }
    if (np == 0) break;

    int ready = poll(pfds, np, -1);
    if (ready < 0) {
      if (errno == EINTR) continue;
      break;
    }

    for (nfds_t k = 0; k < np; k++) {
      if (!(pfds[k].revents & (POLLIN | POLLHUP | POLLERR | POLLNVAL))) continue;
      BoltProveJob* job = &jobs[pmap[k]];
      for (;;) {
        ssize_t got = read(job->fd, chunk, sizeof(chunk));
        if (got > 0) {
          boltprove_append(job, chunk, (size_t)got);
          continue;
        }
        if (got == 0) {
          boltprove_reap(job);
          active--;
          break;
        }
        if (errno == EINTR) continue;
        if (errno == EAGAIN || errno == EWOULDBLOCK) break;
        boltprove_reap(job);
        active--;
        break;
      }
    }
  }

  for (size_t j = 0; j < njobs; j++) {
    if (jobs[j].pid > 0 || jobs[j].fd >= 0) {
      boltprove_reap(&jobs[j]);
    }
  }

  size_t total = njobs - 1;
  for (size_t j = 0; j < njobs; j++) {
    total += 1 + jobs[j].len;
  }

  char* out = malloc(total ? total : 1);
  size_t pos = 0;
  if (out != NULL) {
    for (size_t j = 0; j < njobs; j++) {
      out[pos++] = jobs[j].tag;
      if (jobs[j].len > 0 && jobs[j].buf != NULL) {
        memcpy(out + pos, jobs[j].buf, jobs[j].len);
        pos += jobs[j].len;
      }
      if (j + 1 < njobs) {
        out[pos++] = '\0';
      }
    }
  }

  for (size_t j = 0; j < njobs; j++) {
    free(jobs[j].buf);
  }
  free(jobs);
  free(pfds);
  free(pmap);
  free(fields);
  free(lanes_s);
  free(heap);
  free(spec);

  Term s = io_str(e, out != NULL ? out : "", out != NULL ? pos : 0);
  free(out);
  return s;
}

static void __attribute__((constructor)) boltprove_batch_use(void) {
  io_eff(CID(boltprove.batch), boltprove_batch_run);
}
