#!/bin/sh
# The WoW Forever client of some players only lists addons with a LegacyManager_Camelot.toc.
# Keep it identical to LegacyManager.toc (run before every release).
cd "$(dirname "$0")/.." && cp LegacyManager.toc LegacyManager_Camelot.toc && echo "LegacyManager_Camelot.toc synced"
