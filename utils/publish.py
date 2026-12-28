#!/usr/bin/env python3

import argparse
import json
import plistlib
import re
import shutil
import subprocess
import sys
from pathlib import Path
from xml.etree import ElementTree

from termcolor import colored
from yaspin import yaspin
from yaspin.spinners import Spinners

PROJECT = "Moblin.xcodeproj"
SCHEME = "Moblin"
BUILD_PATH = Path("build/publish")
NOTARY_KEYCHAIN_PROFILE = "Moblin"
MAC_INSTALLER_BACKGROUND_PATH = Path("utils/mac_installer_background.png")
GITHUB_REMOTE = "origin"
GITHUB_REPOSITORY = "eerimoq/moblin"


def run(description, command):
    with yaspin(Spinners.dots, text=description, color="cyan", timer=" ({})") as spinner:
        try:
            output = subprocess.run(command, capture_output=True, text=True, check=True).stdout
        except subprocess.CalledProcessError as e:
            spinner.fail(colored("✘", "red"))
            print(e.stdout)
            print(e.stderr, file=sys.stderr)
            sys.exit(e.returncode)
        spinner.ok(colored("✔", "green"))
    return output


def read_setting(path, name):
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        match = re.match(rf"\s*{name}\s*=\s*(\S+)", line)
        if match:
            return match.group(1)
    return sys.exit(f"{name} not found in {path}.")


def write_plist(path, value):
    with open(path, "wb") as fout:
        plistlib.dump(value, fout)


def archive(platform, destination, work_path):
    archive_path = work_path / f"{SCHEME}.xcarchive"
    run(
        f"Creating {platform} archive",
        [
            "xcodebuild",
            "archive",
            "-project",
            PROJECT,
            "-scheme",
            SCHEME,
            "-configuration",
            "Release",
            "-destination",
            destination,
            "-archivePath",
            str(archive_path),
            "-allowProvisioningUpdates",
        ],
    )
    return archive_path


def export(description, archive_path, work_path, export_options):
    export_options_path = work_path / "ExportOptions.plist"
    write_plist(export_options_path, export_options)
    export_path = work_path / "export"
    run(
        description,
        [
            "xcodebuild",
            "-exportArchive",
            "-archivePath",
            str(archive_path),
            "-exportOptionsPlist",
            str(export_options_path),
            "-exportPath",
            str(export_path),
            "-allowProvisioningUpdates",
        ],
    )
    return export_path


def create_tag(tag):
    run(f"Creating tag {tag}", ["git", "tag", tag])


def build_numbers(platform):
    tags = run(f"Listing {platform} tags", ["git", "tag", "--list", f"{platform}-*"]).split()
    matches = [re.fullmatch(rf"{platform}-.+-(\d+)", tag) for tag in tags]
    return [int(match.group(1)) for match in matches if match]


def next_mac_test_build_number():
    return max([*build_numbers("ios"), *[number + 1 for number in build_numbers("mac")], 1])


def delete_github_test_releases(keep_tag):
    releases = json.loads(
        run(
            "Listing GitHub releases",
            [
                "gh",
                "release",
                "list",
                "--repo",
                GITHUB_REPOSITORY,
                "--limit",
                "1000",
                "--json",
                "tagName,isPrerelease",
            ],
        )
    )
    for release in releases:
        tag = release["tagName"]
        if release["isPrerelease"] and re.fullmatch(r"mac-.+-\d+", tag) and tag != keep_tag:
            run(
                f"Deleting GitHub test release {tag}",
                ["gh", "release", "delete", tag, "--repo", GITHUB_REPOSITORY, "--yes"],
            )


def create_github_release(tag, name, pkg_path, release):
    run(f"Pushing tag {tag}", ["git", "push", GITHUB_REMOTE, tag])
    command = [
        "gh",
        "release",
        "create",
        tag,
        str(pkg_path),
        "--repo",
        GITHUB_REPOSITORY,
        "--verify-tag",
        "--title",
        f"Moblin for Mac {name}",
    ]
    if release:
        notes = f"Download {pkg_path.name} and open it to install or update Moblin on your Mac."
    else:
        notes = (
            "Test build that may be unstable. Most users should use the latest release instead.\n\n"
            f"Download {pkg_path.name} and open it to install or update Moblin on your Mac."
        )
        command += ["--prerelease", "--latest=false"]
    url = run(f"Creating GitHub release {tag}", command + ["--notes", notes]).strip()
    delete_github_test_releases(tag)
    return url


def publish_ios(version, team_id):
    work_path = BUILD_PATH / "ios"
    work_path.mkdir(parents=True)
    archive_path = archive("ios", "generic/platform=iOS", work_path)
    export(
        "Uploading ios archive to App Store Connect",
        archive_path,
        work_path,
        {
            "method": "app-store-connect",
            "destination": "upload",
            "teamID": team_id,
            "signingStyle": "automatic",
            "manageAppVersionAndBuildNumber": True,
            "uploadSymbols": True,
        },
    )
    info = plistlib.loads((archive_path / "Info.plist").read_bytes())
    for distribution in reversed(info.get("Distributions", [])):
        if distribution.get("uploadEvent", {}).get("state") == "success":
            create_tag(f"ios-{version}-{distribution.get('uploadedBuildNumber')}")
            return
    sys.exit("Uploaded, but could not find the build number assigned by App Store Connect.")


def find_installer_identity(team_id):
    output = run(
        "Finding Developer ID Installer certificate",
        ["security", "find-identity", "-v", "-p", "basic"],
    )
    for line in output.splitlines():
        match = re.search(rf'"(Developer ID Installer: .* \({team_id}\))"', line)
        if match:
            return match.group(1)
    return sys.exit(f"No Developer ID Installer certificate for team {team_id} in the keychain.")


def create_distribution(component_pkg_path, work_path, title):
    distribution_path = work_path / "distribution.xml"
    run(
        "Creating installer distribution",
        [
            "productbuild",
            "--synthesize",
            "--package",
            str(component_pkg_path),
            str(distribution_path),
        ],
    )
    tree = ElementTree.parse(distribution_path)
    root = tree.getroot()
    ElementTree.SubElement(root, "title").text = f"{SCHEME} {title}"
    for name in ["background", "background-darkAqua"]:
        ElementTree.SubElement(
            root,
            name,
            file=MAC_INSTALLER_BACKGROUND_PATH.name,
            alignment="bottomleft",
            scaling="proportional",
        )
    tree.write(distribution_path, encoding="utf-8", xml_declaration=True)
    return distribution_path


def create_pkg(app_path, work_path, pkg_path, version, name, team_id):
    root_path = work_path / "pkg-root"
    root_path.mkdir()
    run("Copying mac app", ["ditto", str(app_path), str(root_path / app_path.name)])
    component_plist_path = work_path / "components.plist"
    run(
        "Analyzing mac app",
        ["pkgbuild", "--analyze", "--root", str(root_path), str(component_plist_path)],
    )
    components = plistlib.loads(component_plist_path.read_bytes())
    for component in components:
        component["BundleIsRelocatable"] = False
        component["BundleIsVersionChecked"] = False
    write_plist(component_plist_path, components)
    info = plistlib.loads((app_path / "Contents" / "Info.plist").read_bytes())
    component_pkg_path = work_path / f"{SCHEME}-component.pkg"
    run(
        "Creating component package",
        [
            "pkgbuild",
            "--root",
            str(root_path),
            "--component-plist",
            str(component_plist_path),
            "--install-location",
            "/Applications",
            "--identifier",
            f"{info['CFBundleIdentifier']}.pkg",
            "--version",
            version,
            str(component_pkg_path),
        ],
    )
    resources_path = work_path / "resources"
    resources_path.mkdir()
    shutil.copy(MAC_INSTALLER_BACKGROUND_PATH, resources_path)
    run(
        f"Creating {pkg_path.name}",
        [
            "productbuild",
            "--distribution",
            str(create_distribution(component_pkg_path, work_path, name)),
            "--package-path",
            str(work_path),
            "--resources",
            str(resources_path),
            "--sign",
            find_installer_identity(team_id),
            str(pkg_path),
        ],
    )


def publish_mac(version, team_id, release):
    work_path = BUILD_PATH / "mac"
    work_path.mkdir(parents=True)
    if release:
        tag = f"mac-{version}"
        name = version
        pkg_path = BUILD_PATH / f"{SCHEME}-{version}-mac.pkg"
        if run(f"Checking that tag {tag} does not exist", ["git", "tag", "--list", tag]).strip():
            sys.exit(f"Tag {tag} already exists. Bump MARKETING_VERSION before releasing mac.")
    else:
        build_number = next_mac_test_build_number()
        tag = f"mac-{version}-{build_number}"
        name = f"{version} test build {build_number}"
        pkg_path = BUILD_PATH / f"{SCHEME}-{version}-{build_number}-mac.pkg"
    archive_path = archive("mac", "generic/platform=macOS,variant=Mac Catalyst", work_path)
    export_path = export(
        "Exporting Developer ID signed mac app",
        archive_path,
        work_path,
        {
            "method": "developer-id",
            "destination": "export",
            "teamID": team_id,
            "signingStyle": "automatic",
        },
    )
    create_pkg(export_path / f"{SCHEME}.app", work_path, pkg_path, version, name, team_id)
    run(
        "Notarizing",
        [
            "xcrun",
            "notarytool",
            "submit",
            str(pkg_path),
            "--keychain-profile",
            NOTARY_KEYCHAIN_PROFILE,
            "--wait",
        ],
    )
    run("Stapling", ["xcrun", "stapler", "staple", str(pkg_path)])
    run("Checking with Gatekeeper", ["spctl", "--assess", "--type", "install", "-vv", str(pkg_path)])
    create_tag(tag)
    print(f"Created {pkg_path}.")
    print(create_github_release(tag, name, pkg_path, release))


def main():
    parser = argparse.ArgumentParser(
        description=(
            "Upload iOS to App Store Connect and publish a notarized mac installer package as a "
            "GitHub release. Mac is published as a test build, replacing the previous test build "
            "on GitHub, unless --release is given. Creates a git tag per platform."
        )
    )
    parser.add_argument(
        "platforms",
        nargs="*",
        help="Platforms to publish, ios and/or mac. Both by default.",
    )
    parser.add_argument(
        "--release",
        action="store_true",
        help="Publish mac as an official release instead of as a test build.",
    )
    args = parser.parse_args()
    platforms = args.platforms or ["ios", "mac"]
    for platform in platforms:
        if platform not in ["ios", "mac"]:
            parser.error(f"Unknown platform {platform}. Use ios and/or mac.")
    version = read_setting("Config/Base.xcconfig", "MARKETING_VERSION")
    team_id = read_setting("Config/User.xcconfig", "DEVELOPMENT_TEAM")
    shutil.rmtree(BUILD_PATH, ignore_errors=True)
    BUILD_PATH.mkdir(parents=True)
    if "ios" in platforms:
        publish_ios(version, team_id)
    if "mac" in platforms:
        publish_mac(version, team_id, args.release)


main()
