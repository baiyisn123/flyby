#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
PROJECT_DIR = ROOT / "FlyBy.xcodeproj"
PROJECT_FILE = PROJECT_DIR / "project.pbxproj"
SCHEMES_DIR = PROJECT_DIR / "xcshareddata" / "xcschemes"


def xid(label: str) -> str:
    return hashlib.sha1(label.encode("utf-8")).hexdigest()[:24].upper()


def q(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def file_type(path: str, product: bool = False) -> str:
    if product and path.endswith(".app"):
        return "wrapper.application"
    if product and path.endswith(".a"):
        return "archive.ar"
    if product and path.endswith(".xctest"):
        return "wrapper.cfbundle"
    if product:
        return "compiled.mach-o.executable"
    if path.endswith(".swift"):
        return "sourcecode.swift"
    if path.endswith(".xcassets"):
        return "folder.assetcatalog"
    if path.endswith(".xcprivacy"):
        return "text.plist.xml"
    if path.endswith(".xcconfig"):
        return "text.xcconfig"
    if path.endswith(".entitlements"):
        return "text.plist.entitlements"
    if path.endswith(".plist"):
        return "text.plist.xml"
    return "text"


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def swift_files(folder: str) -> list[str]:
    return sorted(rel(path) for path in (ROOT / folder).rglob("*.swift"))


def asset_catalogs(folder: str) -> list[str]:
    root = ROOT / folder
    if not root.exists():
        return []
    return sorted(rel(path) for path in root.rglob("*.xcassets"))


def app_resource_files(folder: str) -> list[str]:
    root = ROOT / folder
    if not root.exists():
        return []
    resources = list(root.rglob("*.xcassets")) + list(root.rglob("*.xcprivacy"))
    return sorted(rel(path) for path in resources)


CORE_SOURCES = swift_files("Sources/FlyByCore")
APP_SOURCES = swift_files("Sources/FlyByApp")
CLI_SOURCES = swift_files("Sources/FlyByCLI")
TEST_SOURCES = swift_files("Tests/FlyByCoreTests")
APP_RESOURCES = app_resource_files("Sources/FlyByApp/Resources")
RELEASE_XCCONFIG = "Xcode/FlyByRelease.xcconfig"
EXPORT_OPTIONS_PLIST = "Xcode/ExportOptions-AppStore.plist"
APP_ENTITLEMENTS = "Xcode/FlyBy.entitlements"
CLI_ENTITLEMENTS = "Xcode/FlyByCLI.entitlements"
SUPPORT_FILES = ["Xcode/Info.plist", APP_ENTITLEMENTS, CLI_ENTITLEMENTS, RELEASE_XCCONFIG, EXPORT_OPTIONS_PLIST]
SWIFT_LANGUAGE_VERSION = "5.9"

PROJECT_ID = xid("project")
ROOT_GROUP_ID = xid("group:root")
PRODUCTS_GROUP_ID = xid("group:products")
SOURCES_GROUP_ID = xid("group:sources")
RESOURCES_GROUP_ID = xid("group:resources")
TESTS_GROUP_ID = xid("group:tests")
XCODE_GROUP_ID = xid("group:xcode")
PRODUCT_GROUP_CHILDREN = []

TARGETS = {
    "FlyByCore": {
        "id": xid("target:FlyByCore"),
        "product": "libFlyByCore.a",
        "product_type": "com.apple.product-type.library.static",
        "sources": CORE_SOURCES,
    },
    "FlyBy": {
        "id": xid("target:FlyBy"),
        "product": "FlyBy.app",
        "product_type": "com.apple.product-type.application",
        "sources": APP_SOURCES,
    },
    "FlyByCLI": {
        "id": xid("target:FlyByCLI"),
        "product": "flyby",
        "product_type": "com.apple.product-type.tool",
        "sources": CLI_SOURCES,
    },
    "FlyByCoreTests": {
        "id": xid("target:FlyByCoreTests"),
        "product": "FlyByCoreTests.xctest",
        "product_type": "com.apple.product-type.bundle.unit-test",
        "sources": TEST_SOURCES,
    },
}

TARGET_DEPENDENCIES = {
    "FlyByCore": [],
    "FlyBy": ["FlyByCore", "FlyByCLI"],
    "FlyByCLI": ["FlyByCore"],
    "FlyByCoreTests": ["FlyByCore"],
}


def build_settings(settings: dict[str, str | list[str]]) -> str:
    lines = ["\t\t\t\tbuildSettings = {"]
    for key in sorted(settings):
        value = settings[key]
        if isinstance(value, list):
            lines.append(f"\t\t\t\t\t{key} = (")
            for item in value:
                lines.append(f"\t\t\t\t\t\t{q(item)},")
            lines.append("\t\t\t\t\t);")
        else:
            lines.append(f"\t\t\t\t\t{key} = {q(value)};")
    lines.append("\t\t\t\t};")
    return "\n".join(lines)


def config_object(
    label: str,
    name: str,
    settings: dict[str, str | list[str]],
    base_configuration_ref: str | None = None,
) -> str:
    base_configuration_line = ""
    if base_configuration_ref:
        base_configuration_line = (
            f"\t\t\tbaseConfigurationReference = {base_configuration_ref} "
            f"/* {Path(RELEASE_XCCONFIG).name} */;\n"
        )
    return f"""{xid('config:' + label + ':' + name)} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
{base_configuration_line}\
{build_settings(settings)}
\t\t\tname = {name};
\t\t}};"""


def config_list(label: str, names: list[str]) -> str:
    children = "\n".join(f"\t\t\t\t{xid('config:' + label + ':' + name)} /* {name} */," for name in names)
    return f"""{xid('config-list:' + label)} /* Build configuration list for {label} */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
{children}
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};"""


def generate_project_file_content() -> str:
    all_file_refs: dict[str, str] = {}
    for path in CORE_SOURCES + APP_SOURCES + CLI_SOURCES + TEST_SOURCES + APP_RESOURCES + SUPPORT_FILES:
        all_file_refs[path] = xid("file:" + path)

    product_refs = {
        name: xid("product:" + data["product"])
        for name, data in TARGETS.items()
    }
    xctest_ref = xid("file:System/Library/Frameworks/XCTest.framework")

    objects: list[str] = []

    # PBXBuildFile
    for target_name, data in TARGETS.items():
        for source in data["sources"]:
            objects.append(
                f"{xid('build:' + target_name + ':' + source)} /* {Path(source).name} in Sources */ = "
                f"{{isa = PBXBuildFile; fileRef = {all_file_refs[source]} /* {Path(source).name} */; }};"
            )

    for target_name in ["FlyBy", "FlyByCLI", "FlyByCoreTests"]:
        objects.append(
            f"{xid('build:' + target_name + ':FlyByCoreProduct')} /* libFlyByCore.a in Frameworks */ = "
            f"{{isa = PBXBuildFile; fileRef = {product_refs['FlyByCore']} /* libFlyByCore.a */; }};"
        )
    objects.append(
        f"{xid('build:FlyByCoreTests:XCTest')} /* XCTest.framework in Frameworks */ = "
        f"{{isa = PBXBuildFile; fileRef = {xctest_ref} /* XCTest.framework */; }};"
    )
    for resource in APP_RESOURCES:
        objects.append(
            f"{xid('build:FlyBy:resource:' + resource)} /* {Path(resource).name} in Resources */ = "
            f"{{isa = PBXBuildFile; fileRef = {all_file_refs[resource]} /* {Path(resource).name} */; }};"
        )

    # PBXFileReference
    for path, ref_id in all_file_refs.items():
        objects.append(
            f"{ref_id} /* {Path(path).name} */ = "
            f"{{isa = PBXFileReference; lastKnownFileType = {file_type(path)}; path = {q(path)}; sourceTree = \"<group>\"; }};"
        )
    objects.append(
        f"{xctest_ref} /* XCTest.framework */ = "
        "{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = XCTest.framework; "
        "path = System/Library/Frameworks/XCTest.framework; sourceTree = SDKROOT; };"
    )
    for target_name, data in TARGETS.items():
        product_ref = product_refs[target_name]
        product = data["product"]
        objects.append(
            f"{product_ref} /* {product} */ = "
            f"{{isa = PBXFileReference; explicitFileType = {file_type(product, product=True)}; includeInIndex = 0; path = {q(product)}; sourceTree = BUILT_PRODUCTS_DIR; }};"
        )

    # PBXFrameworksBuildPhase
    for target_name in TARGETS:
        files: list[str] = []
        if target_name in ["FlyBy", "FlyByCLI", "FlyByCoreTests"]:
            files.append(f"{xid('build:' + target_name + ':FlyByCoreProduct')} /* libFlyByCore.a in Frameworks */")
        if target_name == "FlyByCoreTests":
            files.append(f"{xid('build:FlyByCoreTests:XCTest')} /* XCTest.framework in Frameworks */")
        entries = "\n".join(f"\t\t\t\t{item}," for item in files)
        objects.append(f"""{xid('phase:frameworks:' + target_name)} /* Frameworks */ = {{
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{entries}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};""")

    # PBXSourcesBuildPhase
    for target_name, data in TARGETS.items():
        entries = "\n".join(
            f"\t\t\t\t{xid('build:' + target_name + ':' + source)} /* {Path(source).name} in Sources */,"
            for source in data["sources"]
        )
        objects.append(f"""{xid('phase:sources:' + target_name)} /* Sources */ = {{
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{entries}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};""")

    resource_entries = "\n".join(
        f"\t\t\t\t{xid('build:FlyBy:resource:' + resource)} /* {Path(resource).name} in Resources */,"
        for resource in APP_RESOURCES
    )
    objects.append(f"""{xid('phase:resources:FlyBy')} /* Resources */ = {{
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{resource_entries}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};""")

    copy_cli_script = "\n".join([
        "set -euo pipefail",
        'mkdir -p "$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/MacOS"',
        'cp "$BUILT_PRODUCTS_DIR/flyby" "$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/MacOS/flyby"',
        'chmod 755 "$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/MacOS/flyby"',
        "",
    ])
    objects.append(f"""{xid('phase:copy-cli-helper:FlyBy')} /* Copy flyby CLI helper */ = {{
\t\t\tisa = PBXShellScriptBuildPhase;
\t\t\talwaysOutOfDate = 1;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\tinputFileListPaths = (
\t\t\t);
\t\t\tinputPaths = (
\t\t\t\t"$(BUILT_PRODUCTS_DIR)/flyby",
\t\t\t);
\t\t\tname = "Copy flyby CLI helper";
\t\t\toutputFileListPaths = (
\t\t\t);
\t\t\toutputPaths = (
\t\t\t\t"$(TARGET_BUILD_DIR)/$(CONTENTS_FOLDER_PATH)/MacOS/flyby",
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t\tshellPath = /bin/sh;
\t\t\tshellScript = {q(copy_cli_script)};
\t\t}};""")

    # PBXContainerItemProxy + PBXTargetDependency
    for dependent, dependencies in TARGET_DEPENDENCIES.items():
        for dependency in dependencies:
            proxy = xid("proxy:" + dependent + ":" + dependency)
            dep = xid("dependency:" + dependent + ":" + dependency)
            objects.append(f"""{proxy} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = {PROJECT_ID} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {TARGETS[dependency]['id']};
\t\t\tremoteInfo = {dependency};
\t\t}};""")
            objects.append(f"""{dep} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {TARGETS[dependency]['id']} /* {dependency} */;
\t\t\ttargetProxy = {proxy} /* PBXContainerItemProxy */;
\t\t}};""")

    # PBXGroup
    def group_object(group_id: str, name: str, children: list[str], path: str | None = None) -> str:
        child_lines = "\n".join(f"\t\t\t\t{child}," for child in children)
        path_line = f"\t\t\tpath = {q(path)};\n" if path else ""
        return f"""{group_id} /* {name} */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{child_lines}
\t\t\t);
\t\t\tname = {q(name)};
{path_line}\t\t\tsourceTree = \"<group>\";
\t\t}};"""

    source_children = [all_file_refs[path] + f" /* {Path(path).name} */" for path in CORE_SOURCES + APP_SOURCES + CLI_SOURCES]
    resource_children = [all_file_refs[path] + f" /* {Path(path).name} */" for path in APP_RESOURCES]
    test_children = [all_file_refs[path] + f" /* {Path(path).name} */" for path in TEST_SOURCES]
    xcode_children = [all_file_refs[path] + f" /* {Path(path).name} */" for path in SUPPORT_FILES]
    product_children = [ref + f" /* {TARGETS[name]['product']} */" for name, ref in product_refs.items()]
    objects.append(group_object(SOURCES_GROUP_ID, "Sources", source_children))
    objects.append(group_object(RESOURCES_GROUP_ID, "Resources", resource_children))
    objects.append(group_object(TESTS_GROUP_ID, "Tests", test_children))
    objects.append(group_object(XCODE_GROUP_ID, "Xcode", xcode_children))
    objects.append(group_object(PRODUCTS_GROUP_ID, "Products", product_children))
    objects.append(group_object(ROOT_GROUP_ID, "FlyBy", [
        f"{SOURCES_GROUP_ID} /* Sources */",
        f"{RESOURCES_GROUP_ID} /* Resources */",
        f"{TESTS_GROUP_ID} /* Tests */",
        f"{XCODE_GROUP_ID} /* Xcode */",
        f"{PRODUCTS_GROUP_ID} /* Products */",
    ]))

    # PBXNativeTarget
    for target_name, data in TARGETS.items():
        dependencies = [
            f"{xid('dependency:' + target_name + ':' + dependency)} /* PBXTargetDependency */"
            for dependency in TARGET_DEPENDENCIES[target_name]
        ]
        dependency_entries = "\n".join(f"\t\t\t\t{item}," for item in dependencies)
        build_phases = [
            f"{xid('phase:sources:' + target_name)} /* Sources */",
            f"{xid('phase:frameworks:' + target_name)} /* Frameworks */",
        ]
        if target_name == "FlyBy":
            build_phases.append(f"{xid('phase:resources:FlyBy')} /* Resources */")
            build_phases.append(f"{xid('phase:copy-cli-helper:FlyBy')} /* Copy flyby CLI helper */")
        build_phase_entries = "\n".join(f"\t\t\t\t{phase}," for phase in build_phases)
        objects.append(f"""{data['id']} /* {target_name} */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {xid('config-list:target:' + target_name)} /* Build configuration list for {target_name} */;
\t\t\tbuildPhases = (
{build_phase_entries}
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
{dependency_entries}
\t\t\t);
\t\t\tname = {target_name};
\t\t\tproductName = {target_name};
\t\t\tproductReference = {product_refs[target_name]} /* {data['product']} */;
\t\t\tproductType = {q(data['product_type'])};
\t\t}};""")

    # PBXProject
    target_entries = "\n".join(f"\t\t\t\t{data['id']} /* {name} */," for name, data in TARGETS.items())
    target_attrs = "\n".join(
        f"\t\t\t\t\t{data['id']} = {{CreatedOnToolsVersion = 26.5; LastSwiftMigration = 2650; }};"
        for data in TARGETS.values()
    )
    objects.append(f"""{PROJECT_ID} /* Project object */ = {{
\t\t\tisa = PBXProject;
\t\t\tattributes = {{
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 2650;
\t\t\t\tLastUpgradeCheck = 2650;
\t\t\t\tTargetAttributes = {{
{target_attrs}
\t\t\t\t}};
\t\t\t}};
\t\t\tbuildConfigurationList = {xid('config-list:project')} /* Build configuration list for PBXProject */;
\t\t\tcompatibilityVersion = "Xcode 14.0";
\t\t\tdevelopmentRegion = en;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\ten,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = {ROOT_GROUP_ID} /* FlyBy */;
\t\t\tminimizedProjectReferenceProxies = 1;
\t\t\tpreferredProjectObjectVersion = 77;
\t\t\tproductRefGroup = {PRODUCTS_GROUP_ID} /* Products */;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
{target_entries}
\t\t\t);
\t\t}};""")

    # Build configurations
    common_debug = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CODE_SIGN_STYLE": "Automatic",
        "DEBUG_INFORMATION_FORMAT": "dwarf",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "ENABLE_TESTABILITY": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu17",
        "GCC_DYNAMIC_NO_PIC": "NO",
        "GCC_OPTIMIZATION_LEVEL": "0",
        "MACOSX_DEPLOYMENT_TARGET": "13.0",
        "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
        "ONLY_ACTIVE_ARCH": "YES",
        "SDKROOT": "macosx",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
        "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
        "SWIFT_VERSION": SWIFT_LANGUAGE_VERSION,
    }
    common_release = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CODE_SIGN_STYLE": "Automatic",
        "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
        "ENABLE_NS_ASSERTIONS": "NO",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu17",
        "MACOSX_DEPLOYMENT_TARGET": "13.0",
        "MTL_ENABLE_DEBUG_INFO": "NO",
        "SDKROOT": "macosx",
        "SWIFT_COMPILATION_MODE": "wholemodule",
        "SWIFT_OPTIMIZATION_LEVEL": "-O",
        "SWIFT_VERSION": SWIFT_LANGUAGE_VERSION,
    }
    objects.append(config_object("project", "Debug", common_debug))
    objects.append(config_object("project", "Release", common_release))
    objects.append(config_list("project", ["Debug", "Release"]))

    def target_settings(target_name: str, release: bool) -> dict[str, str | list[str]]:
        base: dict[str, str | list[str]] = {
            "CODE_SIGN_STYLE": "Automatic",
            "MACOSX_DEPLOYMENT_TARGET": "13.0",
            "SDKROOT": "macosx",
            "SWIFT_VERSION": SWIFT_LANGUAGE_VERSION,
        }
        if target_name == "FlyByCore":
            base.update({
                "DEFINES_MODULE": "YES",
                "MACH_O_TYPE": "staticlib",
                "PRODUCT_MODULE_NAME": "FlyByCore",
                "PRODUCT_NAME": "FlyByCore",
                "SKIP_INSTALL": "YES",
            })
            if not release:
                base["ENABLE_TESTABILITY"] = "YES"
        elif target_name == "FlyBy":
            base.update({
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                "CODE_SIGN_ENTITLEMENTS": APP_ENTITLEMENTS,
                "ENABLE_APP_SANDBOX": "YES",
                "ENABLE_DEBUG_DYLIB": "NO",
                "ENABLE_HARDENED_RUNTIME": "YES",
                "ENABLE_INCOMING_NETWORK_CONNECTIONS": "YES",
                "ENABLE_RESOURCE_ACCESS_AUDIO_INPUT": "NO",
                "EXECUTABLE_NAME": "FlyByApp",
                "GENERATE_INFOPLIST_FILE": "NO",
                "INFOPLIST_FILE": "Xcode/Info.plist",
                "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/../Frameworks"],
                "CURRENT_PROJECT_VERSION": "$(FLYBY_CURRENT_PROJECT_VERSION)",
                "DEVELOPMENT_TEAM": "$(FLYBY_DEVELOPMENT_TEAM)",
                "MARKETING_VERSION": "$(FLYBY_MARKETING_VERSION)",
                "PRODUCT_BUNDLE_IDENTIFIER": "$(FLYBY_PRODUCT_BUNDLE_IDENTIFIER)",
                "PRODUCT_NAME": "FlyBy",
                "SKIP_INSTALL": "NO",
            })
        elif target_name == "FlyByCLI":
            base.update({
                "CODE_SIGN_ENTITLEMENTS": "Xcode/FlyByCLI.entitlements",
                "CREATE_INFOPLIST_SECTION_IN_BINARY": "YES",
                "DEVELOPMENT_TEAM": "$(FLYBY_DEVELOPMENT_TEAM)",
                "ENABLE_APP_SANDBOX": "YES",
                "ENABLE_HARDENED_RUNTIME": "YES",
                "ENABLE_OUTGOING_NETWORK_CONNECTIONS": "YES",
                "GENERATE_INFOPLIST_FILE": "YES",
                "OTHER_CODE_SIGN_FLAGS": "$(inherited) -i $(PRODUCT_BUNDLE_IDENTIFIER)",
                "OTHER_SWIFT_FLAGS": "-parse-as-library",
                "PRODUCT_BUNDLE_IDENTIFIER": "$(FLYBY_PRODUCT_BUNDLE_IDENTIFIER).CLI",
                "PRODUCT_MODULE_NAME": "FlyByCLI",
                "PRODUCT_NAME": "flyby",
                "SKIP_INSTALL": "YES",
            })
        elif target_name == "FlyByCoreTests":
            base.update({
                "BUNDLE_LOADER": "",
                "GENERATE_INFOPLIST_FILE": "YES",
                "PRODUCT_BUNDLE_IDENTIFIER": "app.flyby.FlyByCoreTests",
                "PRODUCT_NAME": "FlyByCoreTests",
                "SKIP_INSTALL": "YES",
                "TEST_HOST": "",
            })
        return base

    for target_name in TARGETS:
        app_base_config = all_file_refs[RELEASE_XCCONFIG] if target_name in ["FlyBy", "FlyByCLI"] else None
        objects.append(config_object("target:" + target_name, "Debug", target_settings(target_name, False), app_base_config))
        objects.append(config_object("target:" + target_name, "Release", target_settings(target_name, True), app_base_config))
        objects.append(config_list("target:" + target_name, ["Debug", "Release"]))

    body = "\n".join(f"\t\t{obj}" for obj in sorted(objects))
    content = f"""// !$*UTF8*$!
{{
\tarchiveVersion = 1;
\tclasses = {{
\t}};
\tobjectVersion = 56;
\tobjects = {{
{body}
\t}};
\trootObject = {PROJECT_ID} /* Project object */;
}}
"""

    return content


def buildable_reference(target_name: str) -> str:
    data = TARGETS[target_name]
    return f"""            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{data['id']}"
               BuildableName = "{data['product']}"
               BlueprintName = "{target_name}"
               ReferencedContainer = "container:FlyBy.xcodeproj">
            </BuildableReference>"""


def build_action_entry(target_name: str, build_for_testing: str = "YES", build_for_running: str = "YES") -> str:
    return f"""         <BuildActionEntry
            buildForTesting = "{build_for_testing}"
            buildForRunning = "{build_for_running}"
            buildForProfiling = "{build_for_running}"
            buildForArchiving = "{build_for_running}"
            buildForAnalyzing = "{build_for_running}">
{buildable_reference(target_name)}
         </BuildActionEntry>"""


def scheme_xml(
    name: str,
    build_targets: list[str],
    test_targets: list[str] | None = None,
    launch_target: str | None = None,
) -> str:
    test_targets = test_targets or []
    # Test targets only build for the Test action; building them for Run/Archive
    # tries to compile @testable code against a non-testable Release module.
    build_entries = "\n".join(
        build_action_entry(
            target,
            build_for_running="NO" if TARGETS[target]["product"].endswith(".xctest") else "YES",
        )
        for target in build_targets
    )
    testable_entries = "\n".join(
        f"""         <TestableReference
            skipped = "NO"
            parallelizable = "YES">
{buildable_reference(target)}
         </TestableReference>"""
        for target in test_targets
    )
    launch_reference = buildable_reference(launch_target) if launch_target else ""
    launch_runnable = f"""      <BuildableProductRunnable
         runnableDebuggingMode = "0">
{launch_reference}
      </BuildableProductRunnable>""" if launch_target else ""

    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2650"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES"
      buildArchitectures = "Automatic">
      <BuildActionEntries>
{build_entries}
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
{testable_entries}
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
{launch_runnable}
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def generated_scheme_contents() -> dict[str, str]:
    return {
        "FlyBy.xcscheme": scheme_xml(
            "FlyBy",
            build_targets=["FlyByCore", "FlyByCLI", "FlyBy", "FlyByCoreTests"],
            test_targets=["FlyByCoreTests"],
            launch_target="FlyBy",
        ),
        "FlyByCLI.xcscheme": scheme_xml(
            "FlyByCLI",
            build_targets=["FlyByCore", "FlyByCLI"],
            launch_target="FlyByCLI",
        ),
        "FlyByCore.xcscheme": scheme_xml(
            "FlyByCore",
            build_targets=["FlyByCore", "FlyByCoreTests"],
            test_targets=["FlyByCoreTests"],
        ),
    }


def write_shared_schemes() -> None:
    SCHEMES_DIR.mkdir(parents=True, exist_ok=True)
    for filename, contents in generated_scheme_contents().items():
        (SCHEMES_DIR / filename).write_text(contents, encoding="utf-8")


def write_generated_project() -> None:
    PROJECT_DIR.mkdir(exist_ok=True)
    PROJECT_FILE.write_text(generate_project_file_content(), encoding="utf-8")
    write_shared_schemes()
    print(f"Generated {PROJECT_FILE.relative_to(ROOT)}")


def check_generated_project() -> int:
    expected = {
        PROJECT_FILE: generate_project_file_content(),
        **{
            SCHEMES_DIR / filename: contents
            for filename, contents in generated_scheme_contents().items()
        },
    }
    mismatches: list[Path] = []

    for path, contents in expected.items():
        if not path.exists() or path.read_text(encoding="utf-8") != contents:
            mismatches.append(path)

    if mismatches:
        print("Xcode project is out of date. Run: python3 Scripts/generate_xcode_project.py", file=sys.stderr)
        for path in mismatches:
            print(f"  - {path.relative_to(ROOT)}", file=sys.stderr)
        return 1

    print("Xcode project is up to date.")
    return 0


def main() -> None:
    args = sys.argv[1:]
    if args == ["--check"]:
        raise SystemExit(check_generated_project())
    if args and args not in (["-h"], ["--help"]):
        print(f"error: unknown argument: {args[0]}", file=sys.stderr)
        raise SystemExit(2)
    if args:
        print("Usage: python3 Scripts/generate_xcode_project.py [--check]")
        return

    write_generated_project()


if __name__ == "__main__":
    main()
