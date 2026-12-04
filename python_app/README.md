# MRE Phantom — Python desktop app

Independent Python implementation of the MATLAB **0.3.6** app. All Python code,
dependencies, reference exports, test records and releases live in this folder.
The original MATLAB source and executable are preserved in the parent folder.

## Comparison interface

Python 0.2.0: homogeneous A/B comparison
Independent G-prime/G-double-prime controls above linked cutaway views.
Equivalent harmonic damping ratio = G-double-prime/(2*G-prime), updated
immediately when either modulus changes. Defaults: A = 2/0.2 kPa (5%);
B = 5/1 kPa (10%). Shared density 1000 kg/m^3, geometry and material model.
Cut depth 100 mm; pressure disk diameter 100 mm; MRE phase sampling.
Top pressure disk starts in Shear (SV), elevation +25 degrees. Container
view retains cut-to-bottom; disk view retains top-to-cut. Dotted lines show
omitted geometry. Black awave / white blue-white-red palettes, matching
outlines and vectors. Color/vector scales are shared across both complete
fields, independent of cut depth. Vector gain 0 hides arrows. Save includes
phantom_A and phantom_B folders plus the legacy A export at the root.
Spherical inclusions are not supported. Python/MATLAB Runtime not required.

## Run the Windows distribution

Release names identify the platform: `win_x64`, `mac_arm64` (Apple Silicon),
or `mac_x86_64` (Intel). The original Windows ZIP retains its `_Windows` name.
For Mac installation see [INSTALL_MAC.txt](INSTALL_MAC.txt). Mac packages must
be built and tested on macOS; changing an EXE extension does not convert it.

The GitHub Actions workflow `build-python-mac.yml` runs separate native macOS
builds, nine MATLAB comparisons, source GUI tests and frozen executable tests.
Download the matching artifact from a successful run and extract the nested
app ZIP. Artifacts expire after 30 days; keep a local copy under `releases/`.
The Windows dependency lock is platform-specific; Mac builds resolve
`requirements.txt` and record their own exact package versions.

Extract the release ZIP completely, open `MREPhantomPython`, then run
`MREPhantomPython.exe`. Keep the `_internal` folder beside the executable.
**No Python installation, MATLAB, MATLAB Runtime or Internet connection is
required to run the extracted application.** It is a portable application,
not a system installer. Do not move the EXE away from its accompanying files.

The bundle includes a Python interpreter and dependencies using
[PyInstaller](https://pyinstaller.org/en/stable/operating-mode.html). Windows
builds are produced on Windows; online notebooks do not replace testing this
native Windows GUI. The local build uses an isolated `.venv`, not a new
system-wide Python installation. Third-party notices accompany the application.

## Features and scientific scope

- Default: **Vibrating rigid container**, **Bonded lid**, container-relative view.
- Bonded sidewall/bottom, with either a bonded lid or free top; axisymmetric
  Q1 B-bar FEM with consistent mass and the original 2-by-2 Gauss integration.
- Original top pressure disk: smooth zero-rim pressure profile and nonuniform
  Hankel quadrature; matched exterior with no side/bottom reflections.
- Kelvin–Voigt and springpot models; harmonic and 80-bin short multitone burst.
- Side and interpolated depth-slice views, axial/radial colors and vector arrows,
  laboratory/relative or slow/shear components, manual/automatic color limits.
- Slowed playback, camera/MRE-phase sampling and alias-risk information.
- Automatic standing-like pattern warning in both modes. It is a heuristic,
  not a validated reflection detector; it never changes material parameters.
- Save images, complete complex fields in compressed NPZ and MATLAB-compatible
  MAT files, plus JSON settings and view metadata. No automatic session reload.

The mechanical equations, terminology citations and limitations remain those
of the parent MATLAB [README](../README.md). The convention is
`exp(-i*omega*t)`, with passive `Gc = G' - i G''`. Material properties are inputs;
this is not an MRI acquisition simulator or stiffness inversion. No gun/table
transfer function, slip, nonlinear gel response, heterogeneity or container
flexibility is modeled. Gelatin bonded to a lid is a different boundary condition
from an open or unbonded top. Container-relative motion is not pure shear motion.

Top-disk geometry is an observation region in a half-space. Changing its height
or diameter does not create reflecting boundaries. Its warning therefore suggests
loss modulus or **disk** diameter; the finite-container mode suggests loss or
phantom dimensions. A negative warning cannot exclude interference. The warning
uses the same interior phase-rigidity, node-count and spectral-power thresholds
as MATLAB 0.3.6, independent of the display selector.

The original MATLAB strip demo remains available in the parent folder; this
port targets the current interactive axisymmetric app, not the separate strip demo.

## Develop and validate

Use Python 3.12 on Windows. In this folder, with a standard Python installation:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-lock.txt
.\.venv\Scripts\python.exe app.py
```

`requirements.txt` specifies compatible ranges; `requirements-lock.txt` records
the exact versions used for this build. The existing bundled interpreter on this
computer can also drive `.venv`; the build notes record the actual Python version.

Generate independent references from the unchanged MATLAB app, running from the
parent project folder:

```matlab
addpath(fullfile(pwd,'python_app')); export_reference;
```

Then from `python_app`:

```powershell
.\.venv\Scripts\python.exe validate.py --reference validation/reference
.\.venv\Scripts\python.exe app.py --smoke-test validation/gui_test
.\.venv\Scripts\python.exe build.py
```

The comparison checks complete complex radial/axial/component fields, material
properties, drive spectra, snapshots, camera sampling and warning decisions for
nine cases. Container solver tolerance is relative L2 `1e-5`; top-disk tolerance
is `1e-8`. Independent mechanics checks include a cylindrical Bessel solution,
mesh refinement, passive dissipation, exact bonded displacement and amplitude
scaling. These checks do not establish universal model accuracy.

`build.py` requires current passing numerical and GUI records, packages a new
timestamped release, executes the **actual packaged EXE** with Python/MATLAB paths
removed from its child PATH, and compares its exported fields with Python source
calculations. Release files include numerical and compiled-test records. Builds
that fail retain `INCOMPLETE.txt` and must not be distributed. Build testing is
on the development computer; it is not a clean-machine installation test.

## Files

| File | Purpose |
|---|---|
| `core.py` | Numerical solvers, material properties, synthesis, warnings and exports |
| `app.py` | Qt/Matplotlib interface and background calculation worker |
| `validate.py` | Independent mechanics and MATLAB field comparisons |
| `export_reference.m` | MATLAB reference generation; writes only under this folder |
| `smoke_test.py` | Source and packaged GUI tests |
| `build.py` | Portable Windows build, third-party notices, hashes and compiled checks |

Windows artifacts are unsigned; Mac bundles have ad-hoc signatures without
Developer ID or notarization. No publisher identity, institutional endorsement
or new project distribution license is assigned by this port. The Mac workflow
uploads tested build artifacts to GitHub Actions; it does not publish a GitHub
Release. See [available packages](releases/README.md).
