%global debug_package %{nil}

Name:           init_setup
Version:        1.0
Release:        1%{?dist}
Summary:        Bash scripts for system initialization and setup

License:        GPL
URL:            https://github.com/lumen-rsg/init_setup
Source0:        %{name}-%{version}.tar.gz

ExclusiveArch:  x86_64 aarch64

%description
A package containing two bash scripts:
- **init_setup.sh**: Initial system setup script installed to `/etc/profile.d/`.
- **setup.sh**: Main setup script installed to `/var/setup.sh`.

%prep
%setup -n %{name}-%{version}

%build

%install
install -d %{buildroot}%{_sysconfdir}/profile.d
install -d %{buildroot}/var

install -p -m 0755 init_setup.sh %{buildroot}%{_sysconfdir}/profile.d/init_setup.sh

install -p -m 0755 setup.sh %{buildroot}/var/setup.sh

%files
%{_sysconfdir}/profile.d/init_setup.sh

/var/setup.sh

%changelog
* 26.05.2026 - 1.0-1
- Initial package for init_setup bash scripts
