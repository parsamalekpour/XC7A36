SDI 720p60 V6 — COMPLETE PROJECT BACKUP KIT
===========================================

THE DOWNLOAD KIT vs. YOUR ACTUAL BACKUP
---------------------------------------
This kit includes all 17 supplied V6 design HDL files and seven board
constraints in reference/; the diagnostic scripts and board/MIG setup
reference are also supplied. It is not the actual routed Vivado
project, and it does not contain your locally generated MIG or VIO XCI
files or your tested bitstream. Only your open working Vivado project
has the exact customizations, implementation and known-good binary.

The backup generator creates ONE complete dated ZIP on your PC:
    SDI_720p60_V6_FULL_YYYYMMDD_HHMMSS.zip
plus a small SHA256 sidecar. Keep the final ZIP, not just this kit.
The generator does not reset, build, program, upgrade IP, or change
the original project. It needs enough disk space for the staged native
archive and the final ZIP (potentially several GB). It leaves the
staging folder, and does not delete your old files.

1. CREATE THE BACKUP
--------------------
Extract this kit at:
    D:/FPGA/SDI_720p60_V6_BACKUP_KIT/
Open the working V6 Vivado .xpr and confirm the last working bitstream
is the one from the implementation run. Preferably keep implementation
and bitstream generation complete (no runs in progress).

In the Vivado Tcl Console:
    set ::v6_backup_destination D:/FPGA/V6_Backups
    source D:/FPGA/SDI_720p60_V6_BACKUP_KIT/backup_v6.tcl

Wait until BACKUP COMPLETE and a named ZIP are printed.
Choose a destination OUTSIDE the current project. Use a short path.
The script uses Windows PowerShell to compress and verify files; the
child process's execution policy is local to that invocation, not a
change to your Windows settings. You can inspect the scripts first.
If the final packaging step is blocked, the staged folder is kept.
Recover by running scripts/pack_backup.ps1 directly from PowerShell
with -InputDir <staged folder> -OutputZip <new zip path>. The manual
ZIP-only fallback does not create missing checksums; native archive
can still be opened manually, but test all paths and hooks.

The generator uses Vivado's native archive_project with run results
(default), configuration settings and local IP cache included. It also
copies exact active V6 RTL/XDC and working XCI/PRJ separately, collects
known bitstream pre-/post-hooks and the sibling Tcl helper scripts,
exports project settings, and copies bit/ltx and available reports.

If it stops because the bit/ltx is missing, verify your actual working
files in impl_1. Open the implemented design and export debug probes
with write_debug_probes if needed; do not generate or overwrite a
working bit just to make a backup unless you intentionally rebuild.
A project archive with matching bit and ltx is the intended baseline.

2. BACKUP CONTENTS
------------------
vivado_project.zip       Native archive of actual .xpr and all managed
                         sources/IP/output products/run results.
actual_sources/          Separately exported active V6 .v, .xdc, .xci
                         (or .xcix) and actual MIG .prj.
firmware/                Exact project impl_1 bitstream and debug .ltx
                         (plus optional .bin/.mcs if already generated).
hooks/                   Actual configured run hooks and sibling scripts.
scripts/                 Watcher, timing check, status and backup tools.
reports/                 Available run/timing reports.
reference/               Supplied reference sources and setup notes;
                         these are NOT substituted for actual files.
requirements.txt         Exact Vivado release, FPGA, top, generics,
                         IP versions, XPM libraries and run settings.
backup_manifest.tcl      Exact saved project metadata and hook mapping.
source_manifest.tsv      Mapping of exported sources to original paths.
original_project_settings.tcl
                         Exported project settings for audit only;
                         may contain original machine paths. DO NOT
                         source this to restore the portable backup.
backup_v6.tcl            Generate another full backup from a working project.
restore_v6.tcl           Checksum-verified native project restoration.
rebuild_v6.tcl           Deliberate synthesis/implementation helper.
SHA256SUMS.txt           Hashes of all backup contents except itself.

3. RESTORE / VERIFY ON A CLEAN PC OR FOLDER
-------------------------------------------
Install the exact Vivado release listed in requirements.txt, with
Artix-7 device support and standard MIG/VIO/XPM IP. Do not upgrade
locked IP cores automatically. If switching Vivado releases, treat it
as a separate port, not a proven reproduction.
Extract the final dated ZIP, e.g. into D:/V6Backup.
It must contain vivado_project.zip, actual_sources, backup_manifest.tcl,
restore_v6.tcl and SHA256SUMS.txt at its root.
Close any open Vivado project. Run:

    set ::v6_restore_destination D:/V6_Restored
    source D:/V6Backup/restore_v6.tcl

The destination must NOT exist and must be outside the extracted
backup. The tool verifies SHA256 hashes, expands the native archive,
opens the restored XPR, verifies part/top/generics and presence/locality
of required RTL/XDC/IP and exact MIG XML, and rebinds archived run
hooks to copies inside the restored project. It copies diagnostics
and rebuild helper there. The restored baseline should not need any
of the older V2/V3/V4/V5/V6 upgrade folders.

If restore reports a missing reference or custom hook dependency,
do not delete the original project: resolve it first. The native
archive and separate actual_sources/ copies are both kept. The helper
covers the supplied standard V6 project and same-folder Tcl hook
dependencies; arbitrary custom nested hook dependencies would need
to be checked manually. The primary rebuild authority is the native
archive, not a guessed reconstruction from the reference files.

4. REBUILD (only after successful restore)
-----------------------------------------
You can work directly on the restored .xpr in Vivado. To rebuild with
Tcl, source rebuild_v6.tcl copied beside the restored XPR, then execute:
    v6_rebuild_impl 4
It resets and reruns synthesis and implementation only on the opened
project. Source v6_backup_tools/check_timing.tcl beside your restored
XPR and run report_bus_skew. Review timing/CDC/DRC before generating
a new bitstream. Prior known external RX timing constraints on N2/N1
are a bench-test limitation, not production timing sign-off.
Use the paired .bit/.ltx from firmware/ to program the known-good
original without rebuilding. New builds use the new matching .ltx.
A new placement/route is not guaranteed bit-identical.

5. HARDWARE REQUIREMENTS (known baseline)
----------------------------------------
FPGA: XC7A35T-2CSG324, Vivado part xc7a35tcsg324-2
SDI: 720p60 HD-SDI, 1.485 Gb/s, LMH0341 RX / LMH0340 TX
RXCLK: 148.5 MHz differential pair N2/N1, non-dedicated-clock board
Y1: 100 MHz independent reference; TX oscillator 148.5 MHz
DDR3L: MT41K512M8 family, 512 MiB x8, 1.35 V, native BL8, 400 MHz
       memory clock (800 MT/s), 4:1 UI at 100 MHz, exact saved MIG pinout
CDR/LOS: T6 active low, P17 active high
RX_DIRECT_METER default 0; exact current value and MIG reset polarity
recorded in requirements.txt.
XPM FIFO/CDC and Vivado 7-series primitives/IP required.
Reference setup notes are included; do NOT manually change the actual
working MIG customization or force constraints to pass.

6. VERIFY BEFORE RETIRING ORIGINAL
-----------------------------------
A backup is not tested until restored.
(a) Verify a clean restore with the original Vivado release.
(b) Program original firmware and observe stable 720p60 playback.
(c) Rebuild the restored project, check reports and test new bitstream.
(d) Run the V6 watcher, unplug/reconnect fiber; confirm retries stop,
    TX lock stays high, and live switches resume.
Store the final ZIP and SHA256 sidecar on a separate disk or backup
location. Keep the original until all of these are done.

Validation of this kit: Tcl parse and mocked backup/restore test passed; no access to your installed Vivado, actual XPR, XCI,
routed implementation or working bitstream. Only running the kit
on your PC can generate and prove the full actual-project backup.
