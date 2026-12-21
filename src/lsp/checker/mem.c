// boltmem.probe: cgroup-aware available memory (MiB) and logical CPU count,
// returned as "<avail_mib> <cpus>". Either field is 0 when unreadable.
#include <ctype.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#if defined(__linux__)
#include <sys/sysinfo.h>
#elif defined(__APPLE__)
#include <mach/mach.h>
#include <sys/sysctl.h>
#endif

#if defined(__linux__)
static int boltmem_read_u64_file(const char* path, unsigned long long* out) {
  FILE* f = fopen(path, "r");
  if (f == NULL) return 0;
  char buf[128];
  size_t n = fread(buf, 1, sizeof(buf) - 1, f);
  fclose(f);
  buf[n] = '\0';
  char* p = buf;
  while (*p && isspace((unsigned char)*p)) p++;
  if (*p == '\0' || !isdigit((unsigned char)*p)) return 0;
  char* end = NULL;
  unsigned long long v = strtoull(p, &end, 10);
  if (end == p) return 0;
  *out = v;
  return 1;
}

static unsigned long long boltmem_host_avail_mib(void) {
  FILE* f = fopen("/proc/meminfo", "r");
  if (f != NULL) {
    char line[256];
    while (fgets(line, sizeof(line), f) != NULL) {
      if (strncmp(line, "MemAvailable:", 13) == 0) {
        unsigned long long kb = 0;
        if (sscanf(line + 13, "%llu", &kb) == 1) {
          fclose(f);
          return kb / 1024ULL;
        }
      }
    }
    fclose(f);
  }
  struct sysinfo si;
  if (sysinfo(&si) == 0) {
    unsigned long long unit = si.mem_unit ? (unsigned long long)si.mem_unit : 1ULL;
    unsigned long long bytes = ((unsigned long long)si.freeram + (unsigned long long)si.bufferram) * unit;
    return bytes / (1024ULL * 1024ULL);
  }
  return 0;
}

static int boltmem_cgroup_v2_rel(char* rel, size_t cap) {
  FILE* f = fopen("/proc/self/cgroup", "r");
  if (f == NULL) return 0;
  char line[1024];
  int found = 0;
  while (fgets(line, sizeof(line), f) != NULL) {
    if (strncmp(line, "0::", 3) == 0) {
      char* p = line + 3;
      size_t len = strcspn(p, "\r\n");
      if (len >= cap) len = cap - 1;
      memcpy(rel, p, len);
      rel[len] = '\0';
      if (strcmp(rel, "/") == 0) rel[0] = '\0';
      found = 1;
      break;
    }
  }
  fclose(f);
  return found;
}

static unsigned long long boltmem_cgroup_v2_avail_mib(void) {
  char rel[1024];
  if (!boltmem_cgroup_v2_rel(rel, sizeof(rel))) {
    rel[0] = '\0';
  }
  int has_limit = 0;
  unsigned long long best = 0;
  for (;;) {
    char max_path[1200];
    char cur_path[1200];
    snprintf(max_path, sizeof(max_path), "/sys/fs/cgroup%s/memory.max", rel);
    snprintf(cur_path, sizeof(cur_path), "/sys/fs/cgroup%s/memory.current", rel);
    unsigned long long max_b = 0;
    unsigned long long cur_b = 0;
    if (boltmem_read_u64_file(max_path, &max_b) && max_b > 0 && max_b < (1ULL << 50)) {
      if (!boltmem_read_u64_file(cur_path, &cur_b)) cur_b = 0;
      unsigned long long avail_b = max_b > cur_b ? max_b - cur_b : 0;
      unsigned long long avail_m = avail_b / (1024ULL * 1024ULL);
      if (avail_m == 0) avail_m = 1;
      if (!has_limit || avail_m < best) {
        best = avail_m;
        has_limit = 1;
      }
    }
    if (rel[0] == '\0') break;
    char* slash = strrchr(rel, '/');
    if (slash == NULL || slash == rel) {
      rel[0] = '\0';
    } else {
      *slash = '\0';
    }
  }
  return has_limit ? best : 0;
}

static unsigned long long boltmem_cgroup_v1_avail_mib(void) {
  char rel[1024];
  rel[0] = '\0';
  FILE* f = fopen("/proc/self/cgroup", "r");
  if (f != NULL) {
    char line[1024];
    while (fgets(line, sizeof(line), f) != NULL) {
      char* c1 = strchr(line, ':');
      if (c1 == NULL) continue;
      char* c2 = strchr(c1 + 1, ':');
      if (c2 == NULL) continue;
      size_t ctr_len = (size_t)(c2 - (c1 + 1));
      if (ctr_len > 0 && strstr(c1 + 1, "memory") != NULL && strstr(c1 + 1, "memory") < c2) {
        char* p = c2 + 1;
        size_t len = strcspn(p, "\r\n");
        if (len >= sizeof(rel)) len = sizeof(rel) - 1;
        memcpy(rel, p, len);
        rel[len] = '\0';
        if (strcmp(rel, "/") == 0) rel[0] = '\0';
        break;
      }
    }
    fclose(f);
  }
  int has_limit = 0;
  unsigned long long best = 0;
  for (;;) {
    char max_path[1200];
    char cur_path[1200];
    snprintf(max_path, sizeof(max_path), "/sys/fs/cgroup/memory%s/memory.limit_in_bytes", rel);
    snprintf(cur_path, sizeof(cur_path), "/sys/fs/cgroup/memory%s/memory.usage_in_bytes", rel);
    unsigned long long max_b = 0;
    unsigned long long cur_b = 0;
    if (boltmem_read_u64_file(max_path, &max_b) && max_b > 0 && max_b < (1ULL << 50)) {
      if (!boltmem_read_u64_file(cur_path, &cur_b)) cur_b = 0;
      unsigned long long avail_b = max_b > cur_b ? max_b - cur_b : 0;
      unsigned long long avail_m = avail_b / (1024ULL * 1024ULL);
      if (avail_m == 0) avail_m = 1;
      if (!has_limit || avail_m < best) {
        best = avail_m;
        has_limit = 1;
      }
    }
    if (rel[0] == '\0') break;
    char* slash = strrchr(rel, '/');
    if (slash == NULL || slash == rel) {
      rel[0] = '\0';
    } else {
      *slash = '\0';
    }
  }
  return has_limit ? best : 0;
}

static unsigned long long boltmem_cgroup_v2_cpus(void) {
  char rel[1024];
  if (!boltmem_cgroup_v2_rel(rel, sizeof(rel))) {
    rel[0] = '\0';
  }
  int has_limit = 0;
  unsigned long long best = 0;
  for (;;) {
    char path[1200];
    snprintf(path, sizeof(path), "/sys/fs/cgroup%s/cpu.max", rel);
    FILE* f = fopen(path, "r");
    if (f != NULL) {
      char qbuf[64];
      unsigned long long period = 0;
      if (fscanf(f, "%63s %llu", qbuf, &period) == 2 && period > 0 && isdigit((unsigned char)qbuf[0])) {
        unsigned long long quota = strtoull(qbuf, NULL, 10);
        if (quota > 0) {
          unsigned long long c = (quota + period - 1ULL) / period;
          if (c == 0) c = 1;
          if (!has_limit || c < best) {
            best = c;
            has_limit = 1;
          }
        }
      }
      fclose(f);
    }
    if (rel[0] == '\0') break;
    char* slash = strrchr(rel, '/');
    if (slash == NULL || slash == rel) {
      rel[0] = '\0';
    } else {
      *slash = '\0';
    }
  }
  return has_limit ? best : 0;
}

static unsigned long long boltmem_avail_mib(void) {
  unsigned long long host = boltmem_host_avail_mib();
  unsigned long long cg = boltmem_cgroup_v2_avail_mib();
  if (cg == 0) cg = boltmem_cgroup_v1_avail_mib();
  if (host > 0 && cg > 0) return host < cg ? host : cg;
  return cg > 0 ? cg : host;
}

static unsigned long long boltmem_cpus(void) {
  long n = sysconf(_SC_NPROCESSORS_ONLN);
  unsigned long long host = n > 0 ? (unsigned long long)n : 0;
  unsigned long long cg = boltmem_cgroup_v2_cpus();
  if (host > 0 && cg > 0) return host < cg ? host : cg;
  return cg > 0 ? cg : host;
}
#elif defined(__APPLE__)
static unsigned long long boltmem_avail_mib(void) {
  unsigned long long avail = 0;
  vm_statistics64_data_t vm;
  mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
  if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count) == KERN_SUCCESS) {
    unsigned long long pages = (unsigned long long)vm.free_count +
                               (unsigned long long)vm.inactive_count +
                               (unsigned long long)vm.purgeable_count;
    avail = (pages * (unsigned long long)vm_page_size) / (1024ULL * 1024ULL);
  }
  uint64_t total = 0;
  size_t len = sizeof(total);
  if (sysctlbyname("hw.memsize", &total, &len, NULL, 0) == 0 && total > 0) {
    unsigned long long total_m = (unsigned long long)(total / (1024ULL * 1024ULL));
    if (avail == 0 || avail > total_m) avail = total_m;
  }
  return avail;
}

static unsigned long long boltmem_cpus(void) {
  long n = sysconf(_SC_NPROCESSORS_ONLN);
  return n > 0 ? (unsigned long long)n : 0;
}
#else
static unsigned long long boltmem_avail_mib(void) {
  return 0;
}

static unsigned long long boltmem_cpus(void) {
  long n = sysconf(_SC_NPROCESSORS_ONLN);
  return n > 0 ? (unsigned long long)n : 0;
}
#endif

Term boltmem_probe_run(Env e, Term* f, IoWork* w) {
  (void)f;
  (void)w;
  unsigned long long avail = boltmem_avail_mib();
  unsigned long long cpus = boltmem_cpus();
  if (avail > (unsigned long long)UINT32_MAX) avail = (unsigned long long)UINT32_MAX;
  if (cpus > (unsigned long long)UINT32_MAX) cpus = (unsigned long long)UINT32_MAX;
  char buf[64];
  int len = snprintf(buf, sizeof(buf), "%llu %llu", avail, cpus);
  if (len < 0) len = 0;
  return io_str(e, buf, (size_t)len);
}

static void __attribute__((constructor)) boltmem_probe_use(void) {
  io_eff(CID(boltmem.probe), boltmem_probe_run);
}
