# Project delivery

The user wants a standalone Windows app for external users alongside ongoing
MATLAB development. Keep the MATLAB source and standalone distribution aligned.

- Preserve the original strip demo and the axisymmetric model assumptions.
- After functional app changes, run appropriate validation and rebuild the
  executable/installer with `build_mre_app` before reporting a release ready.
  If building is blocked, clearly identify which source changes are not yet
  represented in the executable.
- Use a new version for changed public releases and preserve earlier release
  folders. Do not overwrite a published artifact silently.
- Maintain INSTALL_AND_USE.txt, including the free MATLAB Runtime download
  instructions and matching MATLAB release/update requirements.
- Do not bundle simulation outputs or unrelated local data into installers.
- Distinguish source/GUI validation, compiled execution checks, and testing on
  a machine with only Runtime installed; report only checks actually completed.
- Public upload, publisher identity, distribution licensing, and certificate
  signing require the user's chosen destination/details. Building locally is
  already authorized.
