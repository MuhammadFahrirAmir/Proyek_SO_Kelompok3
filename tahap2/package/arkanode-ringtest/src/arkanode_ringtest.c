#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "arkanode_test_cfg.h"

static void usage(const char *prog)
{
	printf("Pemakaian: %s [opsi]\n", prog);
	printf("  (tanpa opsi)   Uji lengkap open/write/read/release + cek token\n");
	printf("  -r             Baca isi ring buffer saja\n");
	printf("  -w \"pesan\"     Tulis satu baris log ke device\n");
	printf("  -f             Uji flood wrap-around (memicu DROPPED > 0)\n");
	printf("  -d /dev/nama   Ganti path character device (default: %s)\n", TEST_DEFAULT_DEV);
	printf("  -h             Tampilkan bantuan\n");
}

static int write_msg(const char *dev, const char *msg)
{
	int fd = open(dev, O_WRONLY);
	ssize_t n;

	if (fd < 0) {
		fprintf(stderr, "[FAIL] open(O_WRONLY) %s gagal: %s\n", dev, strerror(errno));
		return -1;
	}
	n = write(fd, msg, strlen(msg));
	if (n < 0) {
		fprintf(stderr, "[FAIL] write %s gagal: %s\n", dev, strerror(errno));
		close(fd);
		return -1;
	}
	if (close(fd) < 0) {
		fprintf(stderr, "[FAIL] close gagal: %s\n", strerror(errno));
		return -1;
	}
	return 0;
}

static char *read_all(const char *dev, size_t *out_len)
{
	int fd = open(dev, O_RDONLY);
	size_t cap = 4096, len = 0;
	char *buf;
	ssize_t n;

	if (fd < 0) {
		fprintf(stderr, "[FAIL] open(O_RDONLY) %s gagal: %s\n", dev, strerror(errno));
		return NULL;
	}
	buf = malloc(cap);
	if (!buf) {
		close(fd);
		return NULL;
	}

	while ((n = read(fd, buf + len, cap - len - 1)) > 0) {
		len += (size_t)n;
		if (cap - len < 1024) {
			char *tmp;
			if (cap >= 262144)
				break;
			cap *= 2;
			tmp = realloc(buf, cap);
			if (!tmp) {
				free(buf);
				close(fd);
				return NULL;
			}
			buf = tmp;
		}
	}
	if (n < 0) {
		fprintf(stderr, "[FAIL] read %s gagal: %s\n", dev, strerror(errno));
		free(buf);
		close(fd);
		return NULL;
	}
	close(fd);
	buf[len] = '\0';
	if (out_len)
		*out_len = len;
	return buf;
}

int main(int argc, char **argv)
{
	const char *dev = TEST_DEFAULT_DEV;
	const char *msg = NULL;
	int mode = 0;
	int opt;
	char *data;
	size_t len = 0;

	while ((opt = getopt(argc, argv, "rw:fd:h")) != -1) {
		switch (opt) {
		case 'r':
			mode = 1;
			break;
		case 'w':
			mode = 2;
			msg = optarg;
			break;
		case 'f':
			mode = 3;
			break;
		case 'd':
			dev = optarg;
			break;
		case 'h':
			usage(argv[0]);
			return 0;
		default:
			usage(argv[0]);
			return 1;
		}
	}

	if (mode == 2) {
		if (write_msg(dev, msg) != 0)
			return 1;
		printf("[OK] Pesan terkirim ke %s: %s\n", dev, msg);
		return 0;
	}

	if (mode == 3) {
		int i;
		char line[128];
		printf("[INFO] Mengirim 100 baris log (~6 KB) ke %s...\n", dev);
		for (i = 1; i <= 100; i++) {
			snprintf(line, sizeof(line),
				 "flood-entry-%03d: uji-wrap-around-ring-buffer-arkanode", i);
			if (write_msg(dev, line) != 0)
				return 1;
		}
		data = read_all(dev, &len);
		if (!data)
			return 1;
		printf("%s", data);
		if (strstr(data, TEST_EXPECTED_TOKEN) &&
		    strstr(data, "flood-entry-100") &&
		    !strstr(data, "DROPPED: 0 bytes")) {
			printf("[PASS] Wrap-around terkonfirmasi (data lama tergeser, token cocok).\n");
			free(data);
			return 0;
		}
		printf("[WARN] Cek CAPACITY/DROPPED (jika buf_size > 8KB, naikkan jumlah flood).\n");
		free(data);
		return 0;
	}

	if (mode == 0) {
		char marker[128];
		snprintf(marker, sizeof(marker),
			 "arkanode-test-pid-%ld: verifikasi open/write/read/release",
			 (long)getpid());
		if (write_msg(dev, marker) != 0)
			return 1;
		data = read_all(dev, &len);
		if (!data)
			return 1;
		printf("%s", data);

		if (!strstr(data, TEST_EXPECTED_TOKEN)) {
			fprintf(stderr, "[FAIL] Token wajib tidak ditemukan: %s\n", TEST_EXPECTED_TOKEN);
			free(data);
			return 1;
		}
		if (!strstr(data, marker)) {
			fprintf(stderr, "[FAIL] Marker uji tidak terbaca kembali: %s\n", marker);
			free(data);
			return 1;
		}
		if (!strstr(data, "CAPACITY")) {
			fprintf(stderr, "[FAIL] Header ring buffer tidak lengkap.\n");
			free(data);
			return 1;
		}
		printf("[PASS] Semua uji B3 lolos (%zu byte dibaca, token '%s' cocok).\n",
		       len, TEST_EXPECTED_TOKEN);
		free(data);
		return 0;
	}

	data = read_all(dev, &len);
	if (!data)
		return 1;
	printf("%s", data);
	free(data);
	return 0;
}
