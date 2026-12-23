set shell := ["bash", "-euo", "pipefail", "-c"]

project_root := justfile_directory()
derived_data := project_root / "build/DerivedData"
# The source folder and the Xcode project keep the app's first name.
project := "SimpleMenuBarApp"
app_name := "Quick Date Bar"
release_app := derived_data / "Build/Products/Release" / app_name + ".app"
installed_app := "/Applications" / app_name + ".app"

# Release build into build/DerivedData (unsigned; see install).
build:
    ./build.sh

# Build only when a source or project file is newer than the app binary.
build-if-needed:
    #!/usr/bin/env bash
    set -euo pipefail
    binary="{{release_app}}/Contents/MacOS/{{app_name}}"
    if [ -f "$binary" ] && [ -z "$(find "{{project_root}}/{{project}}" "{{project_root}}/{{project}}.xcodeproj" "{{project_root}}/build.sh" -newer "$binary" -print -quit)" ]; then
        echo "{{app_name}}.app is up to date"
    else
        just --justfile "{{justfile()}}" build
    fi

# Build if needed, then restart the app from the build directory.
run: build-if-needed quit
    open "{{release_app}}"

# Quit the app, also under the name it had before 1.1.
[private]
quit:
    #!/usr/bin/env bash
    set -euo pipefail
    for name in "{{app_name}}" SimpleMenuBarApp; do
        if pgrep -xq "$name"; then
            echo "Quitting $name"
            pkill -x "$name"
            sleep 1
        fi
    done

# Build if needed, ad-hoc sign, replace the copy in /Applications, and relaunch it.
install: build-if-needed quit
    #!/usr/bin/env bash
    set -euo pipefail
    rm -rf "{{installed_app}}" /Applications/SimpleMenuBarApp.app
    ditto "{{release_app}}" "{{installed_app}}"
    codesign --force --sign - "{{installed_app}}"
    echo "installed {{installed_app}}"
    open "{{installed_app}}"

# Compile and run the checks (no Xcode test target needed).
test:
    mkdir -p build
    swiftc -swift-version 6 -o build/tests $(ls {{project}}/*.swift | grep -vE '/(main|AppDelegate)\.swift$') Tests/*.swift
    build/tests

# Regenerate the app icon PNGs in AppIcon.appiconset from scripts/make-icon.swift.
icon:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p build
    swiftc -O -o build/make-icon scripts/make-icon.swift
    build/make-icon build/icon-1024.png
    dest="{{project}}/Assets.xcassets/AppIcon.appiconset"
    for spec in "16 1 16" "16 2 32" "32 1 32" "32 2 64" "128 1 128" "128 2 256" "256 1 256" "256 2 512" "512 1 512" "512 2 1024"; do
        set -- $spec
        sips -z "$3" "$3" build/icon-1024.png --out "$dest/icon_${1}x${1}@${2}x.png" >/dev/null
    done
    echo "wrote $dest"

# Cut a release: bump the version, commit, tag, build, zip, push, and publish a GitHub release.
release version:
    #!/usr/bin/env bash
    set -euo pipefail
    version="{{version}}"
    tag="v$version"
    [[ "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "version must look like 1.0 or 1.2.3, got '$version'"; exit 1; }
    [ "$(git branch --show-current)" = "main" ] || { echo "release must run from main (on $(git branch --show-current))"; exit 1; }
    [ -z "$(git status --porcelain)" ] || { echo "working tree is not clean"; git status --short; exit 1; }
    git fetch --quiet --tags origin
    if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then echo "tag $tag already exists"; exit 1; fi
    just --justfile "{{justfile()}}" test
    pbxproj="{{project_root}}/{{project}}.xcodeproj/project.pbxproj"
    build_number="$(grep -m1 'CURRENT_PROJECT_VERSION = ' "$pbxproj" | sed -E 's/.*= ([0-9]+);/\1/')"
    next_build=$((build_number + 1))
    sed -i '' -E "s/MARKETING_VERSION = [^;]+;/MARKETING_VERSION = $version;/; s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = $next_build;/" "$pbxproj"
    git add "$pbxproj"
    git commit -q -m "chore: release $version"
    git tag -a "$tag" -m "Release $version"
    just --justfile "{{justfile()}}" build
    codesign --force --sign - "{{release_app}}"
    zip="{{project_root}}/build/QuickDateBar-$version.zip"
    rm -f "$zip"
    ditto -c -k --keepParent "{{release_app}}" "$zip"
    git push origin main "$tag"
    notes="The app is ad-hoc signed. After unzipping, right-click Quick Date Bar.app and choose Open the first time (or allow it under System Settings › Privacy & Security), since Gatekeeper blocks double-clicking unsigned downloads."
    gh release create "$tag" "$zip" --title "$version" --notes "$notes" --generate-notes
    echo "released $tag with $(basename "$zip")"

clean:
    rm -rf build
