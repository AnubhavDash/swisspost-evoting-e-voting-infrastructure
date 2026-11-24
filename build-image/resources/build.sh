#!/usr/bin/env bash
#
# (c) Copyright 2026 Swiss Post Ltd.
#

# Builds the e-voting ecosystem (e-voting, verifier, data-integration-service) and the shared internal dependencies (crypto-primitives,
# crypto-primitives-ts, testdata, e-voting-libraries) from source, then archives the result in build.tar.gz. See -h / --help for options.
#
# When verifier or data-integration-service pin a version of an internal dependency that differs from e-voting's, the script logs a WARN,
# clones the missing version into a sibling directory named <dep>-<version>, and builds it alongside e-voting's version, so the dependent
# project's Maven build can resolve it from the local ~/.m2 repository.

set -o errexit

############################################################
# Defaults
############################################################

evoting_version="master"
verifier_version="master"
data_integration_service_version="master"
fullexport="false"
mvn_settings=""
repository_base_url="https://gitlab.com/swisspost-evoting/"
export_dir="/home/baseuser/data"

# ANSI color codes used by the logging helpers below.
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
GREY='\033[0;90m'
RESET='\033[0m'

############################################################
# Logging helpers
############################################################

info() {
    echo -e "${GREY}$(date +"%T")${RESET} [${BLUE}INFO${RESET}] $1"
}

warn() {
    echo -e "${GREY}$(date +"%T")${RESET} [${YELLOW}WARN${RESET}] $1${RESET}"
}

error() {
    echo -e "${RED}$(date +"%T") [ERROR] $1${RESET}"
}

############################################################
# Workspace helpers
############################################################

# Remove every directory the script may produce, so a re-run starts from a clean slate.
clean() {
    rm -rf e-voting
    rm -rf crypto-primitives*
    rm -rf testdata*
    rm -rf e-voting-libraries*
    rm -rf verifier
    rm -rf data-integration-service
    rm -rf e-voting-infrastructure
}

# Strip the "resolved" URLs from every package-lock.json so subsequent npm installs do not contact the original registry (offline / mirrored builds).
scrub_package_locks() {
    find . \
        -type f -name 'package-lock.json' \
        -not -path "**/node_modules/**" \
        -not -path "**/target/**" \
        -not -path "**/dist/**" \
        -not -path "**/vendor/**" \
        -exec sed -i '/"resolved": "http.*/d' {} \;
}

############################################################
# Pom version helpers
############################################################

# Extract the value of a Maven property from a pom file. Returns empty if the file or the property is absent, so callers can use this both as a
# "must exist" extraction (e-voting, whose pinned versions are treated as canonical) and a "may exist" extraction (verifier and the
# data-integration-service, which only pin some of the four internal dependencies).
extract_pom_version() {
    local property="$1"
    local pom_file="$2"
    if [ ! -f "$pom_file" ]; then
        echo ""
        return
    fi
    grep -oP "(?<=<${property}\>).*(?=</${property}>)" "$pom_file" 2>/dev/null | head -n 1 || true
}

# Record an extra internal-dep version for later clone + build, if it differs from e-voting's pinned version. Deduplicates extras so that two
# top-level projects pinning the same divergent version only trigger one clone + build.
#   $1 — name of the bash array variable that holds the extras for this dep
#   $2 — e-voting's pinned version (the canonical version)
#   $3 — pinning top-level project name (for the WARN message)
#   $4 — dep display name (for the WARN message)
#   $5 — version pinned by the top-level project (empty means "no extra to add")
add_extra_if_diverges() {
    local extras_var="$1"
    local evoting="$2"
    local pinning_project="$3"
    local dep_display="$4"
    local pinned="$5"

    if [ -z "$pinned" ] || [ "$pinned" = "$evoting" ]; then
        return 0
    fi
    warn "${pinning_project} pins ${dep_display} ${pinned}, which differs from e-voting's ${evoting}. An extra clone + build will be performed."
    local -n extras_ref="$extras_var"
    local existing
    for existing in "${extras_ref[@]:-}"; do
        if [ "$existing" = "$pinned" ]; then
            return 0
        fi
    done
    extras_ref+=("$pinned")
}

############################################################
# Clone helpers
############################################################

# Shallow-clone a top-level project at the requested version. The "master" sentinel means clone the master branch; otherwise we expect a tag
# named <project>-<version>.
clone_top_level_project() {
    local project="$1"
    local version="$2"
    local repo_url="$3"
    if [ "$version" = "master" ]; then
        git clone --depth 1 -b master "$repo_url"
    else
        git clone --depth 1 -b "${project}-${version}" "$repo_url"
    fi
}

# Shallow-clone an internal dep at a specific version into a target directory. Fails fast with a clear ERROR message if the corresponding git tag
# does not exist in the remote.
clone_dep_at_version() {
    local dep="$1"
    local repo_url="$2"
    local version="$3"
    local target_dir="$4"
    local tag="${dep}-${version}"

    if [ -d "$target_dir" ]; then
        return 0
    fi

    if ! git ls-remote --tags --exit-code "$repo_url" "refs/tags/${tag}" >/dev/null 2>&1; then
        error "Tag '${tag}' not found in ${repo_url}. Cannot resolve internal dependency. Aborting."
        exit 1
    fi

    git clone --depth 1 -b "$tag" "$repo_url" "$target_dir"
}

# Clone the e-voting (canonical) version of an internal dep into <dep>/, then clone each extra version into <dep>-<version>/.
#   $1 — dep name (also the canonical target directory)
#   $2 — repo URL
#   $3 — e-voting's pinned version (cloned into <dep>/)
#   $4 — name of the bash array variable holding the extra versions
clone_dep_family() {
    local dep="$1"
    local repo_url="$2"
    local evoting="$3"
    local extras_var="$4"

    clone_dep_at_version "$dep" "$repo_url" "$evoting" "$dep"

    local -n extras_ref="$extras_var"
    local v
    for v in "${extras_ref[@]:-}"; do
        [ -z "$v" ] && continue
        clone_dep_at_version "$dep" "$repo_url" "$v" "${dep}-${v}"
    done
}

############################################################
# Build helpers
############################################################

# Maven options shared by every module build. Populated by main() once mvn_settings is known.
maven_options=""

# Run mvn clean install on a single module directory.
build_module() {
    local module="$1"
    info "Building $module. Please wait..."
    mvn $maven_options -f "$module"
    info "$module successfully built!"
}

# Build the canonical (e-voting) directory of an internal dep, then every extra version directory cloned alongside it.
#   $1 — dep name (also the canonical directory name)
#   $2 — name of the bash array variable holding the extra versions
build_dep_family() {
    local dep="$1"
    local extras_var="$2"

    build_module "$dep"

    local -n extras_ref="$extras_var"
    local v
    for v in "${extras_ref[@]:-}"; do
        [ -z "$v" ] && continue
        build_module "${dep}-${v}"
    done
}

############################################################
# Archive helpers
############################################################

# Emit the list of sibling directories that hold the extra versions of an internal dep, in the form "<dep>-<version>/ " separated by spaces, so it
# can be appended verbatim to a tar argument list. Emits nothing if there are no extras.
list_extra_export_folders() {
    local dep="$1"
    local extras_var="$2"

    local -n extras_ref="$extras_var"
    local v
    for v in "${extras_ref[@]:-}"; do
        [ -z "$v" ] && continue
        printf "%s-%s/ " "$dep" "$v"
    done
}

############################################################
# Help banner
############################################################

print_help() {
    echo "Usage: build.sh [OPTIONS]"
    echo "Runs the e-voting build process and hashes computation. Exports the result in an archive in ${export_dir}."
    echo "Note that this script performs the build omitting the execution of tests (unit and integration) such that it can be done faster."
    echo
    echo -e '-ev, --evoting-version [VERSION] \t Provide a specific e-voting version to be cloned. Default is master branch as available on '${repository_base_url}e-voting/e-voting.
    echo -e '-vv, --verifier-version [VERSION] \t Provide a specific verifier version to be cloned. Default is master branch as available on '${repository_base_url}verifier/verifier.
    echo -e '-dv, --data-integration-service-version [VERSION] \t Provide a specific data-integration-service version to be cloned. Default is master branch as available on '${repository_base_url}e-voting/data-integration-service.
    echo -e '-fe, --full-export \t\t Activate full export in the final archive. Default content is e-voting, e-voting-infrastructure, verifier and hashes_256.txt.'
    echo -e '-ms, --maven-settings [PATH] \t Provide a custom maven settings file for the build process. Default is empty.'
    echo
    echo "WARN: This script is meant to be used in a Docker container running the evoting-build Docker image."
}

############################################################
# MAIN
############################################################

# Parse command-line arguments.
while [[ $# -gt 0 ]]; do
    case $1 in
        -ev|--evoting-version)
            evoting_version="$2"
            shift 2
            ;;
        -vv|--verifier-version)
            verifier_version="$2"
            shift 2
            ;;
        -dv|--data-integration-service-version)
            data_integration_service_version="$2"
            shift 2
            ;;
        -fe|--full-export)
            fullexport="true"
            shift
            ;;
        -ms|--maven-settings)
            mvn_settings="-s $2"
            shift 2
            ;;
        -h|--help)
            print_help
            exit 0
            ;;
        -*)
            info "Unknown option $1"
            exit 1
            ;;
    esac
done

# Verify the build environment then clean the workspace.
./environment-checker.sh
clean
git config --global advice.detachedHead false

# Clone the three top-level projects.
info "Cloning top-level projects. Please wait..."
clone_top_level_project "e-voting"                  "$evoting_version"                  "${repository_base_url}e-voting/e-voting.git"
clone_top_level_project "verifier"                  "$verifier_version"                 "${repository_base_url}verifier/verifier.git"
clone_top_level_project "data-integration-service"  "$data_integration_service_version" "${repository_base_url}e-voting/data-integration-service.git"

# Probe for a matching end-to-end version (used at archive time).
e_voting_infrastructure_version=$(mvn help:evaluate -Dexpression=project.version -q -DforceStdout -f e-voting/pom.xml)
e_voting_infrastructure_tag="$(git ls-remote --tags ${repository_base_url}e-voting/e-voting-infrastructure.git | sed -n "s|.*refs/tags/\(\(e-voting-\)\?infrastructure-${e_voting_infrastructure_version}\)$|\1|p" | head -n 1)" || true

# Extract pinned internal-dep versions from each top-level project.
# E-voting's pinned versions are treated as canonical: they drive the canonical clone directories (crypto-primitives/, crypto-primitives-ts/,
# testdata/, e-voting-libraries/).
evoting_crypto_primitives=$(extract_pom_version    "crypto-primitives.version"    "e-voting/evoting-dependencies/pom.xml")
evoting_crypto_primitives_ts=$(extract_pom_version "crypto-primitives-ts.version" "e-voting/voting-client/pom.xml")
evoting_testdata=$(extract_pom_version             "testdata.version"             "e-voting/evoting-dependencies/pom.xml")
evoting_e_voting_libraries=$(extract_pom_version   "e-voting-libraries.version"   "e-voting/evoting-dependencies/pom.xml")

# Verifier pins e-voting-libraries and testdata directly; crypto-primitives comes in transitively via e-voting-libraries.
verifier_e_voting_libraries=$(extract_pom_version "e-voting-libraries.version" "verifier/pom.xml")
verifier_testdata=$(extract_pom_version           "testdata.version"           "verifier/pom.xml")

# Data-integration-service pins crypto-primitives, e-voting-libraries and testdata.
dis_crypto_primitives=$(extract_pom_version  "crypto-primitives.version"  "data-integration-service/pom.xml")
dis_e_voting_libraries=$(extract_pom_version "e-voting-libraries.version" "data-integration-service/pom.xml")
dis_testdata=$(extract_pom_version           "testdata.version"           "data-integration-service/pom.xml")

# Collect divergent extra versions, with a WARN per divergence.
declare -a extra_crypto_primitives=()
declare -a extra_crypto_primitives_ts=()
declare -a extra_testdata=()
declare -a extra_e_voting_libraries=()

add_extra_if_diverges extra_crypto_primitives  "$evoting_crypto_primitives"  "data-integration-service" "crypto-primitives"  "$dis_crypto_primitives"

add_extra_if_diverges extra_e_voting_libraries "$evoting_e_voting_libraries" "verifier" "e-voting-libraries" "$verifier_e_voting_libraries"
add_extra_if_diverges extra_e_voting_libraries "$evoting_e_voting_libraries" "data-integration-service" "e-voting-libraries" "$dis_e_voting_libraries"

add_extra_if_diverges extra_testdata           "$evoting_testdata"           "verifier"                 "testdata"           "$verifier_testdata"
add_extra_if_diverges extra_testdata           "$evoting_testdata"           "data-integration-service" "testdata"           "$dis_testdata"

# (crypto-primitives-ts is only pinned by e-voting at the moment; no extras possible today.)

# Clone every internal dep (the e-voting version plus any divergent extras).
info "Cloning internal dependencies (e-voting version + any divergent extras). Please wait..."
clone_dep_family "crypto-primitives"    "${repository_base_url}crypto-primitives/crypto-primitives.git" \
    "$evoting_crypto_primitives"    extra_crypto_primitives
clone_dep_family "crypto-primitives-ts" "${repository_base_url}crypto-primitives/crypto-primitives-ts.git" \
    "$evoting_crypto_primitives_ts" extra_crypto_primitives_ts
clone_dep_family "testdata"             "${repository_base_url}e-voting/testdata.git" \
    "$evoting_testdata"             extra_testdata
clone_dep_family "e-voting-libraries"   "${repository_base_url}e-voting/e-voting-libraries.git" \
    "$evoting_e_voting_libraries"   extra_e_voting_libraries

# Prepare the workspace for build.
scrub_package_locks

# Build everything: each internal-dep family (e-voting version + extras), then the top-level projects.
maven_options="clean install -DskipTests -DskipHashGeneration $mvn_settings"

build_dep_family "crypto-primitives"    extra_crypto_primitives
build_dep_family "crypto-primitives-ts" extra_crypto_primitives_ts
build_dep_family "testdata"             extra_testdata
build_dep_family "e-voting-libraries"   extra_e_voting_libraries

build_module "e-voting"
build_module "verifier"
build_module "data-integration-service"

# Optionally pick up a matching end-to-end project.
export_default_folders="e-voting/ verifier/ data-integration-service/ testdata/"

if [ -n "$e_voting_infrastructure_tag" ]; then
    info "A compatible version of the end-to-end is available. Cloning, please wait..."
    git clone --depth 1 -b "$e_voting_infrastructure_tag" ${repository_base_url}e-voting/e-voting-infrastructure.git
    export_default_folders="${export_default_folders} e-voting-infrastructure/"
    mv e-voting-infrastructure/end-to-end/external/prepare-e2e.sh ${export_dir}
else
    warn "A compatible version of end-to-end is not available. Skipping the clone of the end-to-end."
fi

# Archive everything into build.tar.gz and move it to the export directory.
info "Creating the archive of builds into build.tar.gz. Please wait..."

if [ "$fullexport" = "true" ]; then
    # Include every built version of every internal dep so the archive reflects the complete build context, including any extras built for
    # verifier or data-integration-service.
    full_export_extras="crypto-primitives/ crypto-primitives-ts/ e-voting-libraries/"
    full_export_extras+=" $(list_extra_export_folders "crypto-primitives"    extra_crypto_primitives)"
    full_export_extras+=" $(list_extra_export_folders "crypto-primitives-ts" extra_crypto_primitives_ts)"
    full_export_extras+=" $(list_extra_export_folders "testdata"             extra_testdata)"
    full_export_extras+=" $(list_extra_export_folders "e-voting-libraries"   extra_e_voting_libraries)"
    tar czfh build.tar.gz $export_default_folders $full_export_extras
else
    tar czfh build.tar.gz $export_default_folders
fi

info "Moving the archive build.tar.gz to ${export_dir}. Please wait..."
mv build.tar.gz ${export_dir}

info "Creation of the archive build.tar.gz complete! Please find it in ${export_dir}."
