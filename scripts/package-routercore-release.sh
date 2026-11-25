#!/bin/sh

set -eu

die() {
	echo "package-routercore-release: $*" >&2
	exit 1
}

topdir="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
source_dir="${1:-$topdir/bin/targets/at91/sam9x}"
output_parent="${2:-$topdir}"
release_name="routercore_release"
release_dir="$output_parent/$release_name"
archive="$output_parent/$release_name.zip"

[ -d "$source_dir" ] || die "source directory does not exist: $source_dir"
[ -d "$output_parent" ] || die "output directory does not exist: $output_parent"
[ ! -e "$release_dir" ] || die "output already exists: $release_dir"
[ ! -e "$archive" ] || die "output already exists: $archive"
command -v zip >/dev/null 2>&1 || die "the zip command is required"

for metadata in feeds.buildinfo profiles.json sha256sums; do
	[ -f "$source_dir/$metadata" ] || die "missing $source_dir/$metadata"
done

set -- "$source_dir"/openwrt-*-at91-sam9x-botblox_routercore-ubifs-at91bootstrap-uboot-factory.bin
[ "$#" -eq 1 ] && [ -f "$1" ] || \
	die "expected exactly one RouterCore AT91Bootstrap factory image"
factory_image="$1"

set -- "$source_dir"/openwrt-*-at91-sam9x-botblox_routercore-ubifs-sysupgrade.bin
[ "$#" -eq 1 ] && [ -f "$1" ] || \
	die "expected exactly one RouterCore sysupgrade image"
sysupgrade_image="$1"

factory_name="$(basename "$factory_image")"
sysupgrade_name="$(basename "$sysupgrade_image")"
staging_dir="$(mktemp -d "$output_parent/.routercore-release.XXXXXX")"
staged_release="$staging_dir/$release_name"
trap 'rm -rf "$staging_dir"' EXIT HUP INT TERM

mkdir "$staged_release"
cp "$source_dir/feeds.buildinfo" "$staged_release/"
cp "$source_dir/profiles.json" "$staged_release/"
cp "$factory_image" "$staged_release/"
cp "$sysupgrade_image" "$staged_release/"

for filename in feeds.buildinfo profiles.json "$factory_name" "$sysupgrade_name"; do
	awk -v target="*$filename" \
		'$2 == target { print; found = 1 } END { exit !found }' \
		"$source_dir/sha256sums" || die "missing checksum for $filename"
done > "$staged_release/sha256sums"

(
	cd "$staged_release"
	sha256sum -c sha256sums
)

(
	cd "$staging_dir"
	zip -q -X "$release_name.zip" \
		"$release_name/feeds.buildinfo" \
		"$release_name/profiles.json" \
		"$release_name/sha256sums" \
		"$release_name/$factory_name" \
		"$release_name/$sysupgrade_name"
)

mv "$staged_release" "$release_dir"
mv "$staging_dir/$release_name.zip" "$archive"

echo "Created $release_dir"
echo "Created $archive"
