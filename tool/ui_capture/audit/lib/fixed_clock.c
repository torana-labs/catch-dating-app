// Answers Dart's DateTime.now() in the process that draws the pictures with
// one fixed moment, UI_AUDIT_CLOCK in seconds since 1970. Every other process,
// and every other way to read a clock, keeps the real time, so timeouts and
// file times still work. fixed_clock.mjs builds and loads it.
#define _GNU_SOURCE
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>

int gettimeofday(struct timeval *restrict now, void *restrict zone) {
  (void)zone;
  const char *fixed = getenv("UI_AUDIT_CLOCK");
  if (fixed != NULL && strcmp(program_invocation_short_name, "flutter_tester") == 0) {
    now->tv_sec = (time_t)strtoll(fixed, NULL, 10);
    now->tv_usec = 0;
    return 0;
  }
  struct timespec real;
  if (clock_gettime(CLOCK_REALTIME, &real) != 0) return -1;
  now->tv_sec = real.tv_sec;
  now->tv_usec = real.tv_nsec / 1000;
  return 0;
}
