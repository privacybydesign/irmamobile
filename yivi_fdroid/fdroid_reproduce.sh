#!/usr/bin/env bash
set -euxo pipefail

# =============================================================================
# fdroid_reproduce.sh — Rebuild the APK that F-Droid currently offers, and check
# that it is the same one, apart from the signature.
#
# It uses F-Droid's own recipe, build tool and build server image, so the build
# directory (/home/vagrant/build/org.irmacard.cardemu) and SOURCE_DATE_EPOCH (the
# time of the commit) are the ones F-Droid uses. Both end up in libgojni.so.
#
# It changes the system it runs on, so only run it in a container:
#
#   docker run --rm --platform linux/amd64 \
#     -v "$PWD/yivi_fdroid/fdroid_reproduce.sh:/reproduce.sh:ro" \
#     registry.gitlab.com/fdroid/fdroidserver:buildserver-trixie bash /reproduce.sh
# =============================================================================

APP_ID=org.irmacard.cardemu

# Sets ANDROID_HOME, home_vagrant and fdroidserver.
set +u
source /etc/profile.d/bsenv.sh
set -u

# The same preparation as the "fdroid build" job in the .gitlab-ci.yml of fdroiddata.
apt-get update
apt-get dist-upgrade -y
apt-get install -y curl git jq openjdk-21-jdk-headless sudo unzip
update-alternatives --set java /usr/lib/jvm/java-21-openjdk-amd64/bin/java
sdkmanager "platform-tools" "build-tools;31.0.0"

rm -rf "$fdroidserver"
git clone --depth 1 https://gitlab.com/fdroid/fdroidserver.git "$fdroidserver"
git -C "$home_vagrant/gradlew-fdroid" pull

cd "$home_vagrant"
git clone --depth 1 --filter=blob:none --no-checkout https://gitlab.com/fdroid/fdroiddata.git /tmp/fdroiddata
git -C /tmp/fdroiddata checkout HEAD -- "metadata/$APP_ID.yml" srclibs
mkdir -p metadata build logs tmp unsigned .android .gradle
cp "/tmp/fdroiddata/metadata/$APP_ID.yml" metadata/
cp -r /tmp/fdroiddata/srclibs .
chown -R vagrant "$home_vagrant"

version_code="$(curl -fsS --retry 5 "https://f-droid.org/api/v1/packages/$APP_ID" | jq -er .suggestedVersionCode)"
vagrant_path="$(runuser -l vagrant -c 'printenv PATH')"

# runuser, not sudo: `fdroid build --on-server` removes sudo before it builds.
fdroid() {
  runuser -u vagrant -- env HOME="$home_vagrant" PATH="$fdroidserver:$vagrant_path" \
    PYTHONPATH="$fdroidserver:$fdroidserver/examples" PYTHONUNBUFFERED=true \
    GRADLE_USER_HOME="$home_vagrant/.gradle" fdroid "$@"
}

# With --on-server the build does not fetch these itself.
fdroid fetchsrclibs --verbose "$APP_ID:$version_code"
fdroid build --verbose --on-server --no-tarball "$APP_ID:$version_code"

# Downloads the APK from f-droid.org, copies its signature to ours and verifies that.
if ! fdroid verify --verbose "$APP_ID:$version_code"; then
  set +x
  apk="${APP_ID}_$version_code.apk"
  echo "The rebuilt APK differs from the one of F-Droid. Files that differ (checksum, name):"
  diff <(unzip -v "tmp/$apk" | awk '{print $7, $8}' | sort -k2) \
    <(unzip -v "unsigned/$apk" | awk '{print $7, $8}' | sort -k2) || true
  exit 1
fi
