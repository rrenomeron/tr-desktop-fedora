###############################################################################
# PROJECT NAME CONFIGURATION
###############################################################################
# Name: tr-desktop-fedora
#
# IMPORTANT: This name should be used consistently throughout the repository in:
#   - Justfile: export image_name := env("IMAGE_NAME", "your-name-here")
#   - README.md: # your-name-here (title)
#   - artifacthub-repo.yml: repositoryID: your-name-here
#   - custom/ujust/README.md: localhost/your-name-here:stable (in bootc switch example)
#
# The project name defined here is the single source of truth for your
# custom image's identity. When changing it, update all references above
# to maintain consistency.
###############################################################################

###############################################################################
# MULTI-STAGE BUILD ARCHITECTURE
###############################################################################
# This Containerfile follows the Bluefin architecture pattern as implemented in
# @projectbluefin/distroless. The architecture layers OCI containers together:
#
# 1. Context Stage (ctx) - Combines resources from:
#    - Local build scripts and custom files
#    - @projectbluefin/common - Desktop configuration shared with Aurora 
#    - @ublue-os/akmods - Kernel and additional modules
#    - @ublue-os/brew - Homebrew integration
#    - @rrenomeron/tr-osforge - Shared build scripting
#
# 2. Base Image:
#    - `ghcr.io/ublue-os/silverblue-main:latest` (Fedora and GNOME)
# 
# 3. Customizations:
#    - see build/build.sh and custom/*
#     
#
# See: https://docs.projectbluefin.io/contributing/ for architecture diagram
###############################################################################

# Context stage - combine local and imported OCI container resources
FROM scratch AS ctx

COPY build /build
COPY custom /custom
COPY system_files /system_files
# Copy from OCI containers to distinct subdirectories to avoid conflicts
# Note: Renovate can automatically update these :latest tags to SHA-256 digests for reproducibility
COPY --from=ghcr.io/projectbluefin/common:latest@sha256:97a84cc3c2e3d77e3afa73d9196f707092fcc259b0e62106f0569e28ffe94838 /system_files /oci/common
# This is the kernel from CoreOS
#COPY --from=ghcr.io/ublue-os/akmods:coreos-stable-45-x86_64@sha256:a3e9df2bf3451ef95221033b9319e5a9fbe8e274a3c855f9bc9988796e3bd068 / /oci/akmods
COPY --from=ghcr.io/ublue-os/akmods:main-45-x86_64@sha256:5d75d491952f715f4bafa17a35fd87bbefd37f016cdfd8251227b3ee34455f16 / /oci/akmods
# This is brew
COPY --from=ghcr.io/ublue-os/brew:latest@sha256:4f76d1863640cfadda2a9ac44a7617b44df2422f68e3c2309e6b212676307ff6 /system_files /oci/brew

# Copy from submodule.  We put it under /oci for convenience
COPY tr-osforge/reusable_scripting /oci/tr-osforge

# Base Image stage
# Renovatebot will happily update the Fedora version if you specify a number, which we don't want, since
# the ublue main image will produce beta images before the actual release.
# 
# The convention for ublue-main is "latest" for current Fedora, and "gts" for Fedora-1
FROM ghcr.io/ublue-os/silverblue-main:45@sha256:5337fda85132fc57f18b5214657b334e4c918c0861c7f4d5f59b6e5a998957ea

ARG IMAGE_NAME
ARG TAG

# UNIVERSAL BLUE AKMODS KERNEL SWAP
# Need to do this in a separate RUN instruction because
# Kernel installation needs /tmp to be on the image,
# Not a bind mount elsewhere
# RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
#     --mount=type=cache,dst=/var/cache \
#     --mount=type=cache,dst=/var/log \
# /ctx/oci/tr-osforge/build/akmods-kernel.sh

### OTHER MODIFICATIONS
# 
# Most of the build is delegated to the build scripts
# See build/build.sh for more details.

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \  
    --mount=type=bind,from=ghcr.io/blue-build/modules:latest,src=/modules,dst=/tmp/modules,rw \
    --mount=type=bind,from=ghcr.io/blue-build/cli/build-scripts:latest,src=/scripts/,dst=/tmp/scripts/ \
    /ctx/build/build.sh
    
### LINTING
## Verify final image and contents are correct.
## NOTE: the --skip var-tmpfiles is due to a weird problem involving an unexpected error
##  See https://github.com/rrenomeron/tr-desktop-fedora/actions/runs/25212412017/job/73925606106
RUN bootc container lint 
