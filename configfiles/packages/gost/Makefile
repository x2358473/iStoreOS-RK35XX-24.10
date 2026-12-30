include $(TOPDIR)/rules.mk

PKG_NAME:=gost
PKG_VERSION:=3.3.3
PKG_RELEASE:=1

PKG_SOURCE:=gost_$(PKG_VERSION)_linux_arm64.tar.gz
PKG_SOURCE_URL:=https://github.com/go-gost/gost/releases/download/v$(PKG_VERSION)/
PKG_HASH:=skip
PKG_MIRROR_HASH:=skip

include $(INCLUDE_DIR)/package.mk

define Package/gost
  SECTION:=net
  CATEGORY:=Network
  TITLE:=GO Simple Tunnel v3 (prebuilt arm64)
  URL:=https://github.com/go-gost/gost
  DEPENDS:=@(aarch64) +ca-bundle
endef

define Package/gost/description
  A simple security tunnel written in Golang (v3 prebuilt arm64 binary).
endef

define Package/gost/conffiles
/etc/config/gost
/etc/gost/gost.yaml
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
	$(HOST_TAR) -C $(PKG_BUILD_DIR) -xzf $(DL_DIR)/$(PKG_SOURCE)
endef

define Build/Compile
	true
endef

define Package/gost/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/gost $(1)/usr/bin/gost
	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) $(CURDIR)/files/gost.init $(1)/etc/init.d/gost
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) $(CURDIR)/files/gost.conf $(1)/etc/config/gost
	$(INSTALL_DIR) $(1)/etc/gost
	$(INSTALL_CONF) $(CURDIR)/files/gost.yaml $(1)/etc/gost/gost.yaml
endef

$(eval $(call BuildPackage,gost))
