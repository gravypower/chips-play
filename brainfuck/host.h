#include <stdint.h>

typedef uint64_t u64;

void host_out(u64 value); /* `.` */
u64 host_in(void);        /* `,` */
void program(u64 *tape);
