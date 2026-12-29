Name:       harbour-applemusic
Summary:    Apple Music launcher for Sailfish OS with persistent Gecko session
Version:    0.2.0
Release:    1
Group:      Applications/Multimedia
License:    MIT
BuildArch:  noarch
URL:        https://example.local/harbour-applemusic
Source0:    %{name}-%{version}.tar.bz2

Requires:   sailfish-browser-sparse
Requires:   sailfish-browser-common
Requires:   qtmozembed-qt5

%description
Dedicated Sailfish OS launcher for Apple Music (music.apple.com) using the
native Sailfish OS 5 / Gecko 153 renderer (sailfish-captiveportal -sparse)
with persistent Apple ID session cookies, custom app icons, and optional
storefront/profile configuration.

%prep
%setup -q -n %{name}-%{version}

%install
rm -rf %{buildroot}
install -D -m 0755 bin/%{name} %{buildroot}%{_bindir}/%{name}
install -D -m 0644 %{name}.desktop %{buildroot}%{_datadir}/applications/%{name}.desktop
for s in 86x86 108x108 128x128 172x172; do
    install -D -m 0644 icons/${s}/%{name}.png %{buildroot}%{_datadir}/icons/hicolor/${s}/apps/%{name}.png
done

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
