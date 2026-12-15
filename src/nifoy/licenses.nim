## Embed notices in the CLI so they remain available after installation.
import std/strutils

const
  NimLicense* = staticRead("../../licenses/nim.txt")
  NpmNotices* = staticRead("npm_notices.mjs")
  CliNotices* = staticRead("../../THIRD_PARTY_NOTICES.md").split("## Tools installed separately")[0] &
    "\n## Nifkit\n\n" & staticRead("../../licenses/nifkit.txt") &
    "\n## Nim\n\n" & NimLicense &
    "\n## Dragonbox and Schubfach\n\n" & staticRead("../../licenses/BSL-1.0.txt") &
    "\n## Apache License, Version 2.0\n\n" & staticRead("../../licenses/Apache-2.0.txt")
