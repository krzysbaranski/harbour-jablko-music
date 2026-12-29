Name:       harbour-applemusic
Summary:    Native Apple Music player for Sailfish OS 5 with persistent session and background playback
Version:    0.3.0
Release:    1
Group:      Applications/Multimedia
License:    MIT
URL:        https://github.com/krzysbaranski/harbour-jablko-music
Source0:    %{name}-%{version}.tar.bz2

BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Gui)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  desktop-file-utils

Requires:   sailfishsilica-qt5
Requires:   sailfish-components-webview-qt5-core
Requires:   qtmozembed-qt5

%description
Native Sailfish OS 5 (Gecko 153) Apple Music client using a dedicated native
QWindow for QMozNativeView, persistent Sailjail Apple ID cookies, background
audio playback with flip closed (Nemo.Policy AudioPlayback + backgroundMediaEnabled),
compact Silica controls, and live Sailfish Cover actions.

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
%qmake5_install

desktop-file-install --delete-original \
  --dir %{buildroot}%{_datadir}/applications \
  %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
