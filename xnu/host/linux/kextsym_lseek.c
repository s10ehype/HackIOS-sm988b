/* Linux host compatibility for XNU's SETUP/kextsymboltool.
 *
 * check_all_exports writes symbol sets to /dev/null.  kextsymboltool treats
 * lseek(fd, offset, SEEK_SET) != offset as a fatal write error, matching
 * Darwin's /dev/null.  Linux returns 0 for every seek on /dev/null, so make
 * the returned position match the requested absolute offset.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <sys/types.h>
#include <unistd.h>

typedef off_t (*lseek_fn)(int, off_t, int);

off_t
lseek(int fd, off_t offset, int whence)
{
	static lseek_fn real_lseek;
	off_t r;

	if (real_lseek == 0) {
		real_lseek = (lseek_fn)dlsym(RTLD_NEXT, "lseek");
	}
	if (real_lseek == 0) {
		return (off_t)-1;
	}
	r = real_lseek(fd, offset, whence);
	if (r == 0 && offset != 0) {
		return offset;
	}
	return r;
}
