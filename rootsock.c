#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/select.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    const char *path = "/dev/socket/rootdaemon";
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) { perror("socket"); return 2; }
    struct sockaddr_un a; memset(&a, 0, sizeof(a));
    a.sun_family = AF_UNIX;
    strncpy(a.sun_path, path, sizeof(a.sun_path) - 1);
    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) < 0) { perror("connect"); return 3; }
    if (argc > 1) {
        size_t n = strlen(argv[1]);
        ssize_t w = write(fd, argv[1], n);
        fprintf(stderr, "wrote %zd\n", w);
    }
    if (argc > 2 && strcmp(argv[2], "shutdown") == 0) shutdown(fd, SHUT_WR);
    int timeout_ms = 3000;
    if (argc > 3) timeout_ms = atoi(argv[3]);
    char buf[4096];
    for (;;) {
        fd_set rf; FD_ZERO(&rf); FD_SET(fd, &rf);
        struct timeval tv; tv.tv_sec = timeout_ms / 1000; tv.tv_usec = (timeout_ms % 1000) * 1000;
        int r = select(fd + 1, &rf, NULL, NULL, &tv);
        if (r <= 0) { fprintf(stderr, "[timeout/err r=%d errno=%d]\n", r, errno); break; }
        ssize_t n = read(fd, buf, sizeof(buf));
        if (n <= 0) { fprintf(stderr, "[eof n=%zd errno=%d]\n", n, errno); break; }
        fprintf(stderr, "[got %zd]\n", n);
        fwrite(buf, 1, n, stdout);
    }
    fflush(stdout);
    return 0;
}