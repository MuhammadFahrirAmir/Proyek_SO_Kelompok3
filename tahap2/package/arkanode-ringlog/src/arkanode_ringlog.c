#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/init.h>
#include <linux/fs.h>
#include <linux/kdev_t.h>
#include <linux/cdev.h>
#include <linux/device.h>
#include <linux/slab.h>
#include <linux/mm.h>
#include <linux/vmalloc.h>
#include <linux/uaccess.h>
#include <linux/mutex.h>
#include <linux/timekeeping.h>
#include <linux/version.h>
#include "arkanode_cfg.h"

#define RINGLOG_CLASS_NAME  ARKANODE_DEVNAME "_cls"
#define RINGLOG_MIN_CAP     256U
#define RINGLOG_MAX_CAP     65536U
#define RINGLOG_CHUNK_SIZE  1024U

static unsigned int buf_size = 4096;
module_param(buf_size, uint, 0444);
MODULE_PARM_DESC(buf_size, "Kapasitas ring buffer dalam byte (256..65536)");

static dev_t ring_devt;
static struct cdev ring_cdev;
static struct class *ring_class;
static struct device *ring_device;

static DEFINE_MUTEX(ring_lock);
static char *ring_buf;
static size_t ring_cap;
static size_t ring_head;
static size_t ring_tail;
static size_t ring_used;

static unsigned long ring_opens;
static unsigned long ring_writes;
static unsigned long ring_reads;
static unsigned long ring_dropped;

struct ringlog_ctx {
	struct mutex lock;
	char *snap;
	size_t snap_len;
};

/* Wajib dipanggil saat ring_lock dipegang */
static void ring_push_bytes(const char *data, size_t len)
{
	size_t i;

	for (i = 0; i < len; i++) {
		ring_buf[ring_head] = data[i];
		ring_head = (ring_head + 1) % ring_cap;
		if (ring_used == ring_cap) {
			ring_tail = (ring_tail + 1) % ring_cap;
			ring_dropped++;
		} else {
			ring_used++;
		}
	}
}

static void ring_push_entry_locked(const char *msg)
{
	char prefix[32];
	unsigned long long sec;
	int plen;
	size_t mlen = strlen(msg);

	sec = (unsigned long long)ktime_get_boottime_seconds();
	plen = scnprintf(prefix, sizeof(prefix), "[+%llus] ", sec);
	ring_push_bytes(prefix, (size_t)plen);
	ring_push_bytes(msg, mlen);
	if (mlen == 0 || msg[mlen - 1] != '\n')
		ring_push_bytes("\n", 1);
}

static int ringlog_open(struct inode *inode, struct file *filp)
{
	struct ringlog_ctx *ctx;

	ctx = kzalloc(sizeof(*ctx), GFP_KERNEL);
	if (!ctx)
		return -ENOMEM;

	mutex_init(&ctx->lock);
	filp->private_data = ctx;

	if (mutex_lock_interruptible(&ring_lock)) {
		kfree(ctx);
		return -ERESTARTSYS;
	}
	ring_opens++;
	mutex_unlock(&ring_lock);

	return 0;
}

static int ringlog_release(struct inode *inode, struct file *filp)
{
	struct ringlog_ctx *ctx = filp->private_data;

	if (ctx) {
		kvfree(ctx->snap);
		kfree(ctx);
	}
	return 0;
}

static ssize_t ringlog_read(struct file *filp, char __user *ubuf,
			    size_t count, loff_t *ppos)
{
	struct ringlog_ctx *ctx = filp->private_data;
	size_t to_copy;

	if (*ppos < 0)
		return -EINVAL;

	mutex_lock(&ctx->lock);
	if (!ctx->snap) {
		size_t snap_cap, hdr_len, i;

		if (mutex_lock_interruptible(&ring_lock)) {
			mutex_unlock(&ctx->lock);
			return -ERESTARTSYS;
		}

		snap_cap = ring_cap + 512;
		ctx->snap = kvzalloc(snap_cap, GFP_KERNEL);
		if (!ctx->snap) {
			mutex_unlock(&ring_lock);
			mutex_unlock(&ctx->lock);
			return -ENOMEM;
		}

		ring_reads++;
		hdr_len = scnprintf(ctx->snap, snap_cap,
			"=== Arkanode Ring Buffer Log ===\n"
			"TOKEN    : %s\n"
			"DEVICE   : /dev/%s\n"
			"CAPACITY : %zu bytes | USED: %zu bytes | DROPPED: %lu bytes\n"
			"STATS    : writes=%lu reads=%lu opens=%lu\n"
			"--- ENTRIES (oldest -> newest) ---\n",
			ARKANODE_TOKEN, ARKANODE_DEVNAME,
			ring_cap, ring_used, ring_dropped,
			ring_writes, ring_reads, ring_opens);

		for (i = 0; i < ring_used && (hdr_len + i) < (snap_cap - 1); i++)
			ctx->snap[hdr_len + i] = ring_buf[(ring_tail + i) % ring_cap];

		ctx->snap_len = hdr_len + i;
		mutex_unlock(&ring_lock);
	}

	if ((size_t)*ppos >= ctx->snap_len) {
		mutex_unlock(&ctx->lock);
		return 0;
	}

	to_copy = min_t(size_t, count, ctx->snap_len - (size_t)*ppos);
	if (copy_to_user(ubuf, ctx->snap + *ppos, to_copy)) {
		mutex_unlock(&ctx->lock);
		return -EFAULT;
	}

	*ppos += to_copy;
	mutex_unlock(&ctx->lock);
	return (ssize_t)to_copy;
}

static ssize_t ringlog_write(struct file *filp, const char __user *ubuf,
			     size_t count, loff_t *ppos)
{
	struct ringlog_ctx *ctx = filp->private_data;
	char *kbuf;
	char prefix[32];
	size_t offset = 0;
	size_t chunk;
	char last_ch = '\n';
	unsigned long long sec;
	int plen;

	if (count == 0)
		return 0;

	kbuf = kmalloc(RINGLOG_CHUNK_SIZE, GFP_KERNEL);
	if (!kbuf)
		return -ENOMEM;

	mutex_lock(&ctx->lock);
	kvfree(ctx->snap);
	ctx->snap = NULL;
	ctx->snap_len = 0;
	mutex_unlock(&ctx->lock);

	sec = (unsigned long long)ktime_get_boottime_seconds();
	plen = scnprintf(prefix, sizeof(prefix), "[+%llus] ", sec);

	if (mutex_lock_interruptible(&ring_lock)) {
		kfree(kbuf);
		return -ERESTARTSYS;
	}

	ring_push_bytes(prefix, (size_t)plen);

	while (offset < count) {
		chunk = min_t(size_t, count - offset, RINGLOG_CHUNK_SIZE);
		if (copy_from_user(kbuf, ubuf + offset, chunk)) {
			mutex_unlock(&ring_lock);
			kfree(kbuf);
			return -EFAULT;
		}
		ring_push_bytes(kbuf, chunk);
		last_ch = kbuf[chunk - 1];
		offset += chunk;
	}

	if (last_ch != '\n')
		ring_push_bytes("\n", 1);

	ring_writes++;
	mutex_unlock(&ring_lock);
	kfree(kbuf);

	return (ssize_t)count;
}

static const struct file_operations ringlog_fops = {
	.owner   = THIS_MODULE,
	.open    = ringlog_open,
	.read    = ringlog_read,
	.write   = ringlog_write,
	.release = ringlog_release,
	.llseek  = default_llseek,
};

static int __init ringlog_init(void)
{
	int ret;

	if (buf_size < RINGLOG_MIN_CAP)
		buf_size = RINGLOG_MIN_CAP;
	if (buf_size > RINGLOG_MAX_CAP)
		buf_size = RINGLOG_MAX_CAP;

	ring_cap = buf_size;
	ring_buf = kzalloc(ring_cap, GFP_KERNEL);
	if (!ring_buf)
		return -ENOMEM;

	ring_head = 0;
	ring_tail = 0;
	ring_used = 0;
	ring_opens = 0;
	ring_writes = 0;
	ring_reads = 0;
	ring_dropped = 0;

	ring_push_entry_locked("arkanode-init: ring buffer ready");

	ret = alloc_chrdev_region(&ring_devt, 0, 1, ARKANODE_DEVNAME);
	if (ret < 0)
		goto err_buf;

	cdev_init(&ring_cdev, &ringlog_fops);
	ring_cdev.owner = THIS_MODULE;
	ret = cdev_add(&ring_cdev, ring_devt, 1);
	if (ret < 0)
		goto err_region;

#if LINUX_VERSION_CODE >= KERNEL_VERSION(6, 4, 0)
	ring_class = class_create(RINGLOG_CLASS_NAME);
#else
	ring_class = class_create(THIS_MODULE, RINGLOG_CLASS_NAME);
#endif
	if (IS_ERR(ring_class)) {
		ret = PTR_ERR(ring_class);
		goto err_cdev;
	}

	ring_device = device_create(ring_class, NULL, ring_devt, NULL,
				    "%s", ARKANODE_DEVNAME);
	if (IS_ERR(ring_device)) {
		ret = PTR_ERR(ring_device);
		goto err_class;
	}

	pr_info("arkanode_ringlog: /dev/%s aktif (cap=%zu, major=%d, minor=%d)\n",
		ARKANODE_DEVNAME, ring_cap, MAJOR(ring_devt), MINOR(ring_devt));
	return 0;

err_class:
	class_destroy(ring_class);
err_cdev:
	cdev_del(&ring_cdev);
err_region:
	unregister_chrdev_region(ring_devt, 1);
err_buf:
	kfree(ring_buf);
	return ret;
}

static void __exit ringlog_exit(void)
{
	device_destroy(ring_class, ring_devt);
	class_destroy(ring_class);
	cdev_del(&ring_cdev);
	unregister_chrdev_region(ring_devt, 1);
	kfree(ring_buf);
	pr_info("arkanode_ringlog: /dev/%s dilepas\n", ARKANODE_DEVNAME);
}

module_init(ringlog_init);
module_exit(ringlog_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Arkanode Team - Kelompok 3 IK25B");
MODULE_DESCRIPTION("B3 Character Device Ring Buffer Log Driver");
