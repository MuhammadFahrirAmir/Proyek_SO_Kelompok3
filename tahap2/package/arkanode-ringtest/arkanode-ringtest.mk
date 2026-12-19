ARKANODE_RINGTEST_VERSION = 1.0
ARKANODE_RINGTEST_SITE = $(BR2_EXTERNAL_ARKANODE_EXT_PATH)/package/arkanode-ringtest/src
ARKANODE_RINGTEST_SITE_METHOD = local
ARKANODE_RINGTEST_LICENSE = GPL-2.0

define ARKANODE_RINGTEST_BUILD_CMDS
	$(TARGET_CC) $(TARGET_CFLAGS) -Wall -Wextra -O2 \
		$(@D)/arkanode_ringtest.c -o $(@D)/arkanode-ringtest $(TARGET_LDFLAGS)
endef

define ARKANODE_RINGTEST_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/arkanode-ringtest $(TARGET_DIR)/usr/bin/arkanode-ringtest
endef

$(eval $(generic-package))
