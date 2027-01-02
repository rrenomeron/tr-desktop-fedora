#!/usr/bin/bash

# Universal blue is no longer upgrading the f44 image.
# We will have to manually upgrade its packages until
# we transtion to f45
# Temporary workaround b/c silverblue base image isn't updating
# if [ "$(rpm -E %fedora)" == "44" ]; then
    dnf config-manager setopt \
        negativo17-fedora-multimedia.enabled=1
    dnf5 -y upgrade
# fi