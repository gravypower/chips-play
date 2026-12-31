#!/bin/sh
# Builds chips from the C# code in `dotnet/`, and puts it at `./chips`. The pipeline runs this file.
#
# It needs the SDK of .NET 10. The program itself is in `target/dotnet`, next to its libraries, and
# `./chips` is a link to it. The lock files make sure that each package is the exact one.
set -eu
cd "$(dirname "$0")"
root=$PWD
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
# From this folder on, `dotnet` takes the version of the SDK that global.json names.
cd dotnet
dotnet restore src/Chips/Chips.csproj --locked-mode
dotnet publish src/Chips/Chips.csproj --no-restore --configuration Release \
  "-p:PublishDir=$root/target/dotnet/"
ln -sf target/dotnet/chips "$root/chips"
