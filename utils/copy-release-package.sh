#!/usr/bin/env bash
#
# Copies a freshly built RPM or DEB package into the wp-cli/builds checkout.
#
# Usage: copy-release-package.sh <package> <directory>
#
# Every push to a release-** branch rebuilds wp-cli-release.phar, so the
# package for that version has to be rebuilt along with it: the release
# automation in wp-cli/wp-cli refuses a package that carries a different Phar
# than the one being released. A package for a version that is not released
# yet is therefore replaced.
#
# A package for a published release is never replaced, as users may already
# have installed it. Published releases on wp-cli/wp-cli are what counts: the
# release-by-tag endpoint never returns drafts, whatever the credentials.

set -euo pipefail

if [ "$#" -ne 2 ] || [ ! -f "$1" ] || [ ! -d "$2" ]; then
	echo "Usage: $0 <package> <directory>" >&2
	exit 1
fi

PACKAGE="$1"
NAME="$(basename "$PACKAGE")"
DEST="$2/$NAME"

# Only a plain version is accepted: it ends up in the API path below, and
# php-wpcli_latest_all.deb must never match. The RPM release may carry a
# %{?dist} suffix (wp-cli-3.0.1-3.el9.noarch.rpm).
VERSION_PATTERN='[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.]+)?'
if [[ "$NAME" =~ ^php-wpcli_(${VERSION_PATTERN})_all\.deb$ ]] || [[ "$NAME" =~ ^wp-cli-(${VERSION_PATTERN})-[0-9]+(\.[^.]+)?\.noarch\.rpm$ ]]; then
	VERSION="${BASH_REMATCH[1]}"
else
	echo "::error::Cannot tell the version of $NAME." >&2
	exit 1
fi

if [ -e "$DEST" ]; then
	if cmp -s "$PACKAGE" "$DEST"; then
		echo "$DEST is already up to date."
		exit 0
	fi

	if ERROR="$(gh api "repos/wp-cli/wp-cli/releases/tags/v${VERSION}" --silent 2>&1)"; then
		echo "::notice::v${VERSION} is already released. Keeping the published $DEST."
		exit 0
	fi

	# Fails closed: anything but "no such release" could be a published one.
	if [[ "$ERROR" != *'HTTP 404'* ]]; then
		echo "::error::Could not check whether v${VERSION} is released:" >&2
		printf '%s\n' "$ERROR" >&2
		exit 1
	fi

	echo "::notice::Replacing $DEST, which was built from an earlier push of the release branch."
fi

cp "$PACKAGE" "$DEST"
