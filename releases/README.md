# MATLAB Windows release

The current MATLAB-based Windows application is **v0.2.4**.

- [Windows installer](0.2.4_20261203_124136/installer/MREPhantom_0_2_4_Setup.exe)
- [Windows application ZIP](0.2.4_20261203_124136/MREPhantom_0_2_4_Windows.zip)
- [Installation and free MATLAB Runtime instructions](0.2.4_20261203_124136/INSTALL_AND_USE.txt)
- [Release notes](0.2.4_20261203_124136/RELEASE_NOTES.txt)
- [Executable and installer checksums](0.2.4_20261203_124136/SHA256SUMS.txt)
- [Source checksums at build time](0.2.4_20261203_124136/SOURCE_SHA256SUMS.txt)

Install MATLAB Runtime **R2026a Update 4 or newer within R2026a**, Windows
64-bit. Runtime is free; end users do not need a MATLAB license.

This version defaults to Vibrating rigid container with a Bonded lid and
provides an automatic standing-pattern warning for both vibration methods.
The original top-pressure-disk and strip-demo solvers are preserved.

The source and existing executable/installer were synchronized to the
`codex/python-mac-build` branch on December 3, 2026. All 32 source-manifest
entries and both binary checksums were verified before upload. No solver
changes or rebuild were made during synchronization. The archived release
notes describe its original build; their "No GitHub upload" statement refers
to that earlier build time.

The build record reports passed MATLAB and compiled-executable checks.
Runtime-only-machine acceptance testing remains outstanding; artifacts are
unsigned. Earlier release folders retained on GitHub are historical.

The separate [Python application](../python_app/README.md) has Windows and
Mac builds and does not require MATLAB Runtime.
