#ifndef CUBYZ_COMPAT_SYS_TIMEB_H
#define CUBYZ_COMPAT_SYS_TIMEB_H

#include <sys/types.h>

struct timeb {
    time_t time;
    unsigned short millitm;
    short timezone;
    short dstflag;
};

#endif