/* High-speed dual-stack (IPv4 + IPv6) multi-threaded HTTP/HTTPS CONNECT proxy
 * for macOS -> Android LAN & AWDL (awdl0 <-> owl0) bridge.
 * Compile: clang -O3 -pthread -Wall -Wextra -o mac_wifi_bridge mac_wifi_bridge.c
 * Usage:   ./mac_wifi_bridge [port]   (default: 8888)
 */
#include <arpa/inet.h>
#include <errno.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

#define DEFAULT_PORT 8888
#define HEADER_BUF_SIZE 32768
#define PIPE_BUF_SIZE 262144   /* 256 KB transfer buffer */
#define SOCK_BUF_SIZE 1048576  /* 1 MB socket send/recv buffers */

static void tune_socket(int fd) {
    int one = 1;
    int buf = SOCK_BUF_SIZE;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    setsockopt(fd, SOL_SOCKET, SO_KEEPALIVE, &one, sizeof(one));
    setsockopt(fd, SOL_SOCKET, SO_RCVBUF, &buf, sizeof(buf));
    setsockopt(fd, SOL_SOCKET, SO_SNDBUF, &buf, sizeof(buf));
}

static int send_all(int fd, const char *buf, size_t len) {
    size_t sent = 0;
    while (sent < len) {
        ssize_t n = send(fd, buf + sent, len - sent, 0);
        if (n <= 0) {
            if (n < 0 && errno == EINTR) continue;
            return -1;
        }
        sent += (size_t)n;
    }
    return 0;
}

static int connect_upstream(const char *host, const char *port) {
    struct addrinfo hints, *res = NULL, *p;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;

    if (getaddrinfo(host, port, &hints, &res) != 0) {
        return -1;
    }

    int fd = -1;
    for (p = res; p != NULL; p = p->ai_next) {
        fd = socket(p->ai_family, p->ai_socktype, p->ai_protocol);
        if (fd < 0) continue;
        tune_socket(fd);
        if (connect(fd, p->ai_addr, p->ai_addrlen) == 0) {
            break;
        }
        close(fd);
        fd = -1;
    }
    freeaddrinfo(res);
    return fd;
}

static void relay_bidirectional(int cfd, int rfd) {
    char *buf = malloc(PIPE_BUF_SIZE);
    if (!buf) return;

    int c_open = 1, r_open = 1;
    struct pollfd pfds[2];

    while (c_open || r_open) {
        int nfds = 0;
        int c_idx = -1, r_idx = -1;
        if (c_open) {
            c_idx = nfds;
            pfds[nfds].fd = cfd;
            pfds[nfds].events = POLLIN;
            pfds[nfds].revents = 0;
            nfds++;
        }
        if (r_open) {
            r_idx = nfds;
            pfds[nfds].fd = rfd;
            pfds[nfds].events = POLLIN;
            pfds[nfds].revents = 0;
            nfds++;
        }

        int rc = poll(pfds, nfds, 60000);
        if (rc <= 0) break;

        if (c_idx >= 0 && (pfds[c_idx].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = recv(cfd, buf, PIPE_BUF_SIZE, 0);
            if (n <= 0) {
                shutdown(rfd, SHUT_WR);
                c_open = 0;
            } else if (send_all(rfd, buf, (size_t)n) < 0) {
                break;
            }
        }
        if (r_idx >= 0 && (pfds[r_idx].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = recv(rfd, buf, PIPE_BUF_SIZE, 0);
            if (n <= 0) {
                shutdown(cfd, SHUT_WR);
                r_open = 0;
            } else if (send_all(cfd, buf, (size_t)n) < 0) {
                break;
            }
        }
    }

    free(buf);
}

static void parse_hostport(const char *src, char *host, size_t hlen, char *port, size_t plen, const char *def_port) {
    if (src[0] == '[') {
        const char *end = strchr(src, ']');
        if (end) {
            size_t len = (size_t)(end - (src + 1));
            if (len >= hlen) len = hlen - 1;
            memcpy(host, src + 1, len);
            host[len] = '\0';
            if (end[1] == ':' && end[2] != '\0') {
                snprintf(port, plen, "%s", end + 2);
            } else {
                snprintf(port, plen, "%s", def_port);
            }
            return;
        }
    }
    const char *colon = strrchr(src, ':');
    if (colon) {
        size_t len = (size_t)(colon - src);
        if (len >= hlen) len = hlen - 1;
        memcpy(host, src, len);
        host[len] = '\0';
        snprintf(port, plen, "%s", colon + 1);
    } else {
        snprintf(host, hlen, "%s", src);
        snprintf(port, plen, "%s", def_port);
    }
}

static void *handle_client(void *arg) {
    int cfd = *(int *)arg;
    free(arg);

    tune_socket(cfd);

    struct timeval tv = { .tv_sec = 15, .tv_usec = 0 };
    setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    char *hdr = malloc(HEADER_BUF_SIZE);
    if (!hdr) {
        close(cfd);
        return NULL;
    }

    size_t total = 0;
    char *hdr_end = NULL;
    while (total < HEADER_BUF_SIZE - 1) {
        ssize_t n = recv(cfd, hdr + total, HEADER_BUF_SIZE - 1 - total, 0);
        if (n <= 0) break;
        total += (size_t)n;
        hdr[total] = '\0';
        hdr_end = strstr(hdr, "\r\n\r\n");
        if (hdr_end) break;
    }

    if (!hdr_end) {
        free(hdr);
        close(cfd);
        return NULL;
    }

    tv.tv_sec = 0;
    tv.tv_usec = 0;
    setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    size_t hdr_len = (size_t)((hdr_end + 4) - hdr);
    size_t extra_len = total - hdr_len;
    char *extra = hdr + hdr_len;

    char *line_end = strstr(hdr, "\r\n");
    if (!line_end) {
        free(hdr);
        close(cfd);
        return NULL;
    }
    *line_end = '\0';

    char method[16], target[4096], version[16];
    if (sscanf(hdr, "%15s %4095s %15s", method, target, version) != 3) {
        free(hdr);
        close(cfd);
        return NULL;
    }

    char host[512] = {0}, port[16] = {0};
    int rfd = -1;

    if (strcasecmp(method, "CONNECT") == 0) {
        parse_hostport(target, host, sizeof(host), port, sizeof(port), "443");
        rfd = connect_upstream(host, port);
        if (rfd < 0) {
            const char *resp = "HTTP/1.1 502 Bad Gateway\r\n\r\n";
            send_all(cfd, resp, strlen(resp));
            free(hdr);
            close(cfd);
            return NULL;
        }
        char resp[128];
        int rlen = snprintf(resp, sizeof(resp), "%s 200 Connection Established\r\n\r\n", version);
        if (send_all(cfd, resp, (size_t)rlen) < 0) {
            close(rfd);
            free(hdr);
            close(cfd);
            return NULL;
        }
        if (extra_len > 0) send_all(rfd, extra, extra_len);
    } else {
        const char *path = target;
        char hostport[512] = {0};
        if (strncasecmp(target, "http://", 7) == 0) {
            const char *rest = target + 7;
            const char *slash = strchr(rest, '/');
            if (slash) {
                size_t len = (size_t)(slash - rest);
                if (len >= sizeof(hostport)) len = sizeof(hostport) - 1;
                memcpy(hostport, rest, len);
                hostport[len] = '\0';
                path = slash;
            } else {
                snprintf(hostport, sizeof(hostport), "%s", rest);
                path = "/";
            }
            parse_hostport(hostport, host, sizeof(host), port, sizeof(port), "80");
        } else {
            char *cur = line_end + 2;
            while (cur < hdr_end) {
                char *next = strstr(cur, "\r\n");
                if (!next) break;
                if (strncasecmp(cur, "Host:", 5) == 0) {
                    const char *v = cur + 5;
                    while (*v == ' ' || *v == '\t') v++;
                    size_t len = (size_t)(next - v);
                    if (len >= sizeof(hostport)) len = sizeof(hostport) - 1;
                    memcpy(hostport, v, len);
                    hostport[len] = '\0';
                    break;
                }
                cur = next + 2;
            }
            parse_hostport(hostport, host, sizeof(host), port, sizeof(port), "80");
        }

        if (!host[0]) {
            const char *resp = "HTTP/1.1 400 Bad Request\r\n\r\n";
            send_all(cfd, resp, strlen(resp));
            free(hdr);
            close(cfd);
            return NULL;
        }

        rfd = connect_upstream(host, port);
        if (rfd < 0) {
            const char *resp = "HTTP/1.1 502 Bad Gateway\r\n\r\n";
            send_all(cfd, resp, strlen(resp));
            free(hdr);
            close(cfd);
            return NULL;
        }

        char reqline[4200];
        int rl = snprintf(reqline, sizeof(reqline), "%s %s %s\r\n", method, path, version);
        send_all(rfd, reqline, (size_t)rl);

        char *cur = line_end + 2;
        while (cur < hdr_end) {
            char *next = strstr(cur, "\r\n");
            if (!next) break;
            if (strncasecmp(cur, "Proxy-Connection:", 17) != 0 &&
                strncasecmp(cur, "Proxy-Authorization:", 20) != 0) {
                send_all(rfd, cur, (size_t)(next - cur) + 2);
            }
            cur = next + 2;
        }
        send_all(rfd, "\r\n", 2);
        if (extra_len > 0) send_all(rfd, extra, extra_len);
    }

    free(hdr);
    relay_bidirectional(cfd, rfd);
    close(rfd);
    close(cfd);
    return NULL;
}

int main(int argc, char **argv) {
    int port = DEFAULT_PORT;
    if (argc > 1) port = atoi(argv[1]);
    if (port <= 0 || port > 65535) port = DEFAULT_PORT;

    signal(SIGPIPE, SIG_IGN);

    int lfd = socket(AF_INET6, SOCK_STREAM, 0);
    if (lfd < 0) {
        perror("socket");
        return 1;
    }

    int one = 1, zero = 0;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    setsockopt(lfd, IPPROTO_IPV6, IPV6_V6ONLY, &zero, sizeof(zero));
#ifdef SO_RECV_ANYIF
    /* Allow macOS awdl0 / peer-to-peer interface TCP connections */
    setsockopt(lfd, SOL_SOCKET, SO_RECV_ANYIF, &one, sizeof(one));
#else
    setsockopt(lfd, SOL_SOCKET, 0x1104, &one, sizeof(one));
#endif
    tune_socket(lfd);

    struct sockaddr_in6 addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin6_family = AF_INET6;
    addr.sin6_addr = in6addr_any;
    addr.sin6_port = htons((uint16_t)port);

    if (bind(lfd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        perror("bind");
        close(lfd);
        return 1;
    }

    if (listen(lfd, 512) < 0) {
        perror("listen");
        close(lfd);
        return 1;
    }

    printf("mac_wifi_bridge (dual-stack IPv4+IPv6) listening on [::]:%d\n", port);
    fflush(stdout);

    for (;;) {
        struct sockaddr_storage caddr;
        socklen_t clen = sizeof(caddr);
        int cfd = accept(lfd, (struct sockaddr *)&caddr, &clen);
        if (cfd < 0) {
            if (errno == EINTR) continue;
            continue;
        }

        int *arg = malloc(sizeof(int));
        if (!arg) {
            close(cfd);
            continue;
        }
        *arg = cfd;

        pthread_t tid;
        pthread_attr_t attr;
        pthread_attr_init(&attr);
        pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_DETACHED);
        if (pthread_create(&tid, &attr, handle_client, arg) != 0) {
            free(arg);
            close(cfd);
        }
        pthread_attr_destroy(&attr);
    }

    close(lfd);
    return 0;
}
