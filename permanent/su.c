/*
 * su - Coocaa P9 persistent root wrapper (uses the rootdaemon socket).
 *
 * After the init rc change the rootdaemon socket is world-connectable
 * (0666), so this needs no setuid bit.  It sends the command to
 * /dev/socket/rootdaemon, prints its stdout, strips the daemon's
 * trailing "result <waitStatus> <exitCode>" line and returns <exitCode>.
 *
 * Usage: su -c "command"     or     su command [args...]
 *
 * Installed at /vendor/bin/su, with /vendor/bin/rootsock helper binary.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/socket.h>
#include <sys/un.h>

int main(int argc, char **argv) {
    char cmd[8192];
    size_t pos = 0;
    int start = 1;

    if (argc > 1 && strcmp(argv[1], "-c") == 0) start = 2;
    if (start >= argc) {
        fprintf(stderr, "usage: su -c \"command\"   |   su command [args...]\n");
        return 1;
    }
    for (int i = start; i < argc; i++) {
        size_t n = strlen(argv[i]);
        if (pos + n + 2 >= sizeof(cmd)) break;
        if (i > start) cmd[pos++] = ' ';
        memcpy(cmd + pos, argv[i], n);
        pos += n;
    }
    cmd[pos] = 0;

    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) { perror("su: socket"); return 2; }
    struct sockaddr_un a;
    memset(&a, 0, sizeof(a));
    a.sun_family = AF_UNIX;
    strncpy(a.sun_path, "/dev/socket/rootdaemon", sizeof(a.sun_path) - 1);
    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) < 0) {
        perror("su: connect /dev/socket/rootdaemon");
        return 2;
    }
    ssize_t w = write(fd, cmd, pos);
    if (w < 0) { perror("su: write"); return 2; }

    size_t cap = 16384, len = 0;
    char *buf = malloc(cap);
    if (!buf) return 1;
    for (;;) {
        if (len + 4096 > cap) {
            cap *= 2;
            char *nb = realloc(buf, cap);
            if (!nb) return 1;
            buf = nb;
        }
        ssize_t n = read(fd, buf + len, cap - len - 1);
        if (n <= 0) break;
        len += (size_t)n;
    }
    close(fd);
    buf[len] = 0;

    /* 找最后一行 "result <waitStatus> <exitCode>" */
    char *res = NULL;
    for (ssize_t i = (ssize_t)len - 8; i >= 0; i--) {
        if ((i == 0 || buf[i - 1] == '\n') && strncmp(buf + i, "result ", 7) == 0) {
            res = buf + i;
            break;
        }
    }
    int rc = 0;
    if (res) {
        unsigned long waitstatus = 0;
        int code = 0;
        if (sscanf(res, "result %lu %d", &waitstatus, &code) == 2) {
            size_t outlen = (size_t)(res - buf);
            if (outlen > 0 && buf[outlen - 1] == '\n') outlen--;
            if (outlen > 0) { fwrite(buf, 1, outlen, stdout); fputc('\n', stdout); }
            return code;
        }
    }
    fwrite(buf, 1, len, stdout);
    return rc;
}
