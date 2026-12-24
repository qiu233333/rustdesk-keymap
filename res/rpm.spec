Name:       qiudesk
Version:    1.5.3
Release:    0
Summary:    RPM package
License:    GPL-3.0
URL:        https://github.com/qiu233333/rustdesk-keymap
Vendor:     QiuDesk
Requires:   gtk3 libxcb libXfixes alsa-lib libva2 gstreamer1-plugins-base
Recommends: libayatana-appindicator-gtk3 libxdo

# https://docs.fedoraproject.org/en-US/packaging-guidelines/Scriptlets/

%description
The best open-source remote desktop client software, written in Rust.

%prep
# we have no source, so nothing here

%build
# we have no source, so nothing here

%global __python %{__python3}

%install
mkdir -p %{buildroot}/usr/bin/
mkdir -p %{buildroot}/usr/share/qiudesk/
mkdir -p %{buildroot}/usr/share/qiudesk/files/
mkdir -p %{buildroot}/usr/share/icons/hicolor/256x256/apps/
mkdir -p %{buildroot}/usr/share/icons/hicolor/scalable/apps/
install -m 755 $HBB/target/release/qiudesk %{buildroot}/usr/bin/qiudesk
install $HBB/libsciter-gtk.so %{buildroot}/usr/share/qiudesk/libsciter-gtk.so
install $HBB/res/qiudesk.service %{buildroot}/usr/share/qiudesk/files/
install $HBB/res/128x128@2x.png %{buildroot}/usr/share/icons/hicolor/256x256/apps/qiudesk.png
install $HBB/res/scalable.svg %{buildroot}/usr/share/icons/hicolor/scalable/apps/qiudesk.svg
install $HBB/res/qiudesk.desktop %{buildroot}/usr/share/qiudesk/files/
install $HBB/res/qiudesk-link.desktop %{buildroot}/usr/share/qiudesk/files/

%files
/usr/bin/qiudesk
/usr/share/qiudesk/libsciter-gtk.so
/usr/share/qiudesk/files/qiudesk.service
/usr/share/icons/hicolor/256x256/apps/qiudesk.png
/usr/share/icons/hicolor/scalable/apps/qiudesk.svg
/usr/share/qiudesk/files/qiudesk.desktop
/usr/share/qiudesk/files/qiudesk-link.desktop
/usr/share/qiudesk/files/__pycache__/*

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
    rm /usr/share/applications/qiudesk.desktop || true
    rm /usr/share/applications/qiudesk-link.desktop || true
    update-desktop-database
  ;;
  1)
    # for upgrade
  ;;
esac
