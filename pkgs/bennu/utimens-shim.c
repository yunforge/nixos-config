/*
 * Bennu 复制完成后会用 filetime::set_file_times() 恢复源文件时间戳，
 * utimensat 失败即返回 FileError::PreserveTimes 并中止整个传输；而 GVfs 的
 * MTP FUSE 挂载（gvfsd-fuse）对 utimensat/futimens 返回 ENOTSUP，导致向手机
 * 复制文件必然报 "file operation failed"。
 *
 * 本 shim 只对 /gvfs/mtp:host= 下的路径把 ENOTSUP/ENOSYS 当作成功，其余路径
 * 与错误原样返回。由 pkgs/bennu 的 wrapper 通过 LD_PRELOAD 注入。
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

static int is_gvfs_mtp_path(const char *path)
{
    return path && strstr(path, "/gvfs/mtp:host=") != NULL;
}

static int resolve_path(int dirfd, const char *pathname, char *out, size_t out_size)
{
    if (!pathname || !*pathname)
        return 0;
    if (pathname[0] == '/') {
        size_t len = strlen(pathname);
        if (len >= out_size)
            return 0;
        memcpy(out, pathname, len + 1);
        return 1;
    }

    char base[PATH_MAX];
    if (dirfd == AT_FDCWD) {
        if (!getcwd(base, sizeof base))
            return 0;
    } else {
        char link[64];
        snprintf(link, sizeof link, "/proc/self/fd/%d", dirfd);
        ssize_t n = readlink(link, base, sizeof base - 1);
        if (n <= 0)
            return 0;
        base[n] = '\0';
    }
    int n = snprintf(out, out_size, "%s/%s", base, pathname);
    return n > 0 && (size_t)n < out_size;
}

static int is_gvfs_mtp_fd(int fd)
{
    char link[64], resolved[PATH_MAX];
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    ssize_t n = readlink(link, resolved, sizeof resolved - 1);
    if (n <= 0)
        return 0;
    resolved[n] = '\0';
    return is_gvfs_mtp_path(resolved);
}

static int ignorable(int err)
{
    return err == ENOTSUP || err == ENOSYS;
}

int utimensat(int dirfd, const char *pathname, const struct timespec times[2], int flags)
{
    static int (*real_fn)(int, const char *, const struct timespec *, int);
    if (!real_fn)
        real_fn = dlsym(RTLD_NEXT, "utimensat");
    if (!real_fn) {
        errno = ENOSYS;
        return -1;
    }
    int rc = real_fn(dirfd, pathname, times, flags);
    if (rc == -1 && ignorable(errno)) {
        char full[PATH_MAX];
        if (resolve_path(dirfd, pathname, full, sizeof full) && is_gvfs_mtp_path(full)) {
            errno = 0;
            return 0;
        }
    }
    return rc;
}

int futimens(int fd, const struct timespec times[2])
{
    static int (*real_fn)(int, const struct timespec *);
    if (!real_fn)
        real_fn = dlsym(RTLD_NEXT, "futimens");
    if (!real_fn) {
        errno = ENOSYS;
        return -1;
    }
    int rc = real_fn(fd, times);
    if (rc == -1 && ignorable(errno) && is_gvfs_mtp_fd(fd)) {
        errno = 0;
        return 0;
    }
    return rc;
}

int utimes(const char *filename, const struct timeval times[2])
{
    static int (*real_fn)(const char *, const struct timeval *);
    if (!real_fn)
        real_fn = dlsym(RTLD_NEXT, "utimes");
    if (!real_fn) {
        errno = ENOSYS;
        return -1;
    }
    int rc = real_fn(filename, times);
    if (rc == -1 && ignorable(errno) && is_gvfs_mtp_path(filename)) {
        errno = 0;
        return 0;
    }
    return rc;
}

int lutimes(const char *filename, const struct timeval times[2])
{
    static int (*real_fn)(const char *, const struct timeval *);
    if (!real_fn)
        real_fn = dlsym(RTLD_NEXT, "lutimes");
    if (!real_fn) {
        errno = ENOSYS;
        return -1;
    }
    int rc = real_fn(filename, times);
    if (rc == -1 && ignorable(errno) && is_gvfs_mtp_path(filename)) {
        errno = 0;
        return 0;
    }
    return rc;
}
