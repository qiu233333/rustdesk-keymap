Name:       qiudesk
Version:    1.5.3
Release:    0
Summary:    RPM package
License:    GPL-3.0
URL:        https://github.com/qiu233333/rustdesk-keymap
Vendor:     QiuDesk
Requires:   gtk3 libxcb1 libXfixes3 alsa-utils libXtst6 libva2 gstreamer-plugins-base gstreamer-plugin-pipewire
Recommends: libayatana-appindicator3-1 xdotool
Provides:   libdesktop_drop_plugin.so()(64bit), libdesktop_multi_window_plugin.so()(64bit), libfile_selector_linux_plugin.so()(64bit), libflutter_custom_cursor_plugin.so()(64bit), libflutter_linux_gtk.so()(64bit), libscreen_retriever_plugin.so()(64bit), libtray_manager_plugin.so()(64bit), liburl_launcher_linux_plugin.so()(64bit), libwindow_manager_plugin.so()(64bit), libwindow_size_plugin.so()(64bit), libtexture_rgba_renderer_plugin.so()(64bit)

# https://docs.fedoraproject.org/en-US/packaging-guidelines/Scriptlets/

%description
The best open-source remote desktop client software, written in Rust.

%prep
# we have no source, so nothing here

%build
# we have no source, so nothing here

# %global __python %{__python3}

%install

mkdir -p "%{buildroot}/usr/share/qiudesk" && cp -r ${HBB}/flutter/build/linux/x64/release/bundle/* -t "%{buildroot}/usr/share/qiudesk"
mkdir -p "%{buildroot}/usr/bin"
install -Dm 644 $HBB/res/qiudesk.service -t "%{buildroot}/usr/share/qiudesk/files"
install -Dm 644 $HBB/res/qiudesk.desktop -t "%{buildroot}/usr/share/qiudesk/files"
install -Dm 644 $HBB/res/qiudesk-link.desktop -t "%{buildroot}/usr/share/qiudesk/files"
install -Dm 644 $HBB/res/128x128@2x.png "%{buildroot}/usr/share/icons/hicolor/256x256/apps/qiudesk.png"
install -Dm 644 $HBB/res/scalable.svg "%{buildroot}/usr/share/icons/hicolor/scalable/apps/qiudesk.svg"

%files
/usr/share/qiudesk/*
/usr/share/qiudesk/files/qiudesk.service
/usr/share/icons/hicolor/256x256/apps/qiudesk.png
/usr/share/icons/hicolor/scalable/apps/qiudesk.svg
/usr/share/qiudesk/files/qiudesk.desktop
/usr/share/qiudesk/files/qiudesk-link.desktop

%changelog
# let's skip this for now

%pre
# can do something for centos7
case "$1" in
  1)
    # for install
  ;;
  2)
    # for upgrade
    systemctl stop qiudesk || true
  ;;
esac

%post
cp /usr/share/qiudesk/files/qiudesk.service /etc/systemd/system/qiudesk.service
cp /usr/share/qiudesk/files/qiudesk.desktop /usr/share/applications/
cp /usr/share/qiudesk/files/qiudesk-link.desktop /usr/share/applications/
ln -sf /usr/share/qiudesk/qiudesk /usr/bin/qiudesk
systemctl daemon-reload
systemctl enable qiudesk
systemctl start qiudesk
update-desktop-database

%preun
case "$1" in
  0)
    # for uninstall
    systemctl stop qiudesk || true
    systemctl disable qiudesk || true
    rm /etc/systemd/system/qiudesk.service || true
  ;;
  1)
    # for upgrade
  ;;
esac

%postun
case "$1" in
  0)
    # for uninstall
    rm /usr/bin/qiudesk || true
    rmdir /usr/lib/qiudesk || true
    rmdir /usr/local/qiudesk || true
    rmdir /usr/share/qiudesk || true
    rm /usr/share/applications/qiudesk.desktop || true
    rm /usr/share/applications/qiudesk-link.desktop || true
    update-desktop-database
  ;;
  1)
    # for upgrade
    rmdir /usr/lib/qiudesk || true
    rmdir /usr/local/qiudesk || true
  ;;
esac
