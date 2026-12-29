# Restore user/package-manager PATH precedence after macOS /etc/zprofile (path_helper).
if [[ -x /usr/libexec/path_helper && -r "${CONF_DIR:-$HOME/conf}/profile" ]]; then
  source "${CONF_DIR:-$HOME/conf}/profile"
fi
