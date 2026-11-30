# mre-phantom

Mechanical wave field simulation for imaging parameter selection.

An interactive MATLAB application for exploring the displacement produced by a circular, normally vibrating pressure source in a homogeneous viscoelastic medium. It supports Kelvin–Voigt and springpot materials, harmonic and short multitone excitation, and side/depth-slice views of the resulting waves.

**Scope:** this is a mechanical forward simulator for MRE-related exploration. Material properties are inputs. It does not simulate an MR acquisition or reconstruct material properties from measured data. The displayed cylinder is an observation region in a half-space; it is not a finite phantom with reflecting container walls.

## Getting started

### Run in MATLAB

Open this project folder and run:

```matlab
app = mre_phantom_app;
```

The solver and interface use base MATLAB. Development and standalone packaging have been checked with MATLAB R2026a Update 4; compatibility with older releases has not been established.

1. Choose frequency, storage and loss moduli, density, geometry, and source pressure.
2. Click **Update fields** after changing physical parameters.
3. Adjust depth, phase/time, field component, color scale, or arrows without recomputing the frequency-domain fields.
4. Use **Play** for slowed playback and **Save** to export the panel and numerical data.

### Run without MATLAB

Use the Windows installer supplied with a release. Users need the **free MATLAB Runtime**, not a MATLAB license. The web installer downloads Runtime when required. For the initial R2026a Update 4 build, install the Windows 64-bit R2026a Runtime at Update 4 or newer within that release.

See [installation instructions](INSTALL_AND_USE.txt) and the [official Runtime download](https://www.mathworks.com/products/compiler/matlab-runtime.html). Future releases should be matched to their `BUILD_INFO.txt`.

## MRE terminology and reference

The terminology reference is **Manduca et al., “MR elastography: Principles, guidelines, and terminology,” Magnetic Resonance in Medicine 85(5):2377–2390 (2021)**. The article appeared online in December 2020 and in the May 2021 issue. [DOI](https://doi.org/10.1002/mrm.28627) · [Full text](https://pmc.ncbi.nlm.nih.gov/articles/PMC8495610/).

MRE measures mechanically induced displacement using MR phase and estimates mechanical properties through inversion. The following terminology follows Sections 2–3 of that review; formulas and implementation details in subsequent sections document this repository's code.

| Term | Meaning |
| --- | --- |
| Storage modulus, $G'$ | Elastic, energy-storage component of the shear response. |
| Loss modulus, $G''$ | Dissipative component; measured in Pa, not Pa·s. |
| Complex shear modulus | Combines storage and loss components. |
| Shear modulus magnitude | Magnitude of the complex modulus. |
| Loss tangent | Loss-to-storage modulus ratio. |
| Shear modulus phase angle | Stress–strain phase relation; distinct from displacement or MR phase. |
| Phase speed | Speed of a constant-phase point at a specified frequency. |
| Attenuation | Intrinsic amplitude decay per distance, distinct from geometric spreading. |

Specify frequency and the actual reported quantity: storage modulus, modulus magnitude, and density times squared phase speed are not interchangeable. “Viscosity” also requires an explicit definition. See [Manduca et al., Sections 3.1–3.4](https://pmc.ncbi.nlm.nih.gov/articles/PMC8495610/).

## Symbols, units, and time convention

The solver uses SI units. Controls display moduli in kPa and lengths in mm; displacement maps display micrometers.

| Symbol | Meaning | Unit |
| --- | --- | --- |
| $f$, $f_0$, $\omega=2\pi f$ | Frequency, reference/central frequency, angular frequency | Hz, Hz, rad/s |
| $\rho$, $K$ | Density, bulk modulus | kg/m³, Pa |
| $R$, $H$, $a$ | Observation radius, observation height, driver radius | m |
| $r$, $z$ | Radial coordinate, depth measured into the medium | m |
| $p_0$ | Peak pressure at the center of the source | Pa |
| $U_r$, $U_z$ | Complex radial and axial displacement amplitudes | m |
| $k_s=\beta+i\alpha$ | Complex shear wavenumber | m⁻¹ |
| $\kappa$ | Horizontal/radial transform wavenumber | m⁻¹ |

The code reconstructs physical motion as

$$
u(r,z,t)=\operatorname{Re}\{U(r,z;f)e^{-i\omega t}\}.
$$

Accordingly, its passive complex shear modulus is

$$
G_c(f)=G'(f)-iG''(f),\qquad G''>0.
$$

The review's constitutive discussion writes $G^*=G'+iG''$ with an $e^{+i\omega t}$ convention. Here $G_c$ denotes the code convention explicitly: the positive physical loss modulus is **minus** the imaginary part of `G`, not a negative loss. Magnitude and positive storage/loss values are unchanged by conjugating the convention. Do not mix the two conventions in wave propagation formulas.

Implementation: [axisym_properties.m](axisym_properties.m), [axisym_snapshot.m](axisym_snapshot.m).

## Material models and displayed metrics

### Frequency dependence

The controls specify $G'_0$ and $G''_0$ **at the selected $f_0$**.

**Kelvin–Voigt:**

$$
G_c(f)=G'_0-iG''_0\frac{f}{f_0}
      =G'_0-i\omega\eta,
\qquad \eta=\frac{G''_0}{2\pi f_0}.
$$

**Springpot:** using $\nu$ for the exponent to avoid confusing it with attenuation,

$$
\nu=\frac{2}{\pi}\arctan\!\left(\frac{G''_0}{G'_0}\right),
\qquad
G_c(f)=\frac{G'_0}{\cos(\pi\nu/2)}
       \left(-i\frac{f}{f_0}\right)^\nu.
$$

Thus both springpot moduli scale as $(f/f_0)^\nu$, while their ratio remains constant. This implementation uses these models over the simulated frequency band; it does not fit either model to experimental data.

### Shear propagation

The code evaluates

$$
k_s=\omega\sqrt{\frac{\rho}{G_c}}=\beta+i\alpha,
\qquad
c_s=\frac{\omega}{\beta},\qquad
\lambda_s=\frac{2\pi}{\beta},\qquad
\ell_{1/e}=\frac{1}{\alpha}.
$$

For a plane wave, $e^{i k_s d-i\omega t}$ has amplitude factor $e^{-\alpha d}$. The GUI's “Shear speed” is $c_s$, and its “1/e amplitude” is $\ell_{1/e}$. The latter is a distance, not a propagation speed.

For $M=|G_c|=\sqrt{G'^2+G''^2}$, equivalent real-valued expressions checked by `validate_axisym` are

$$
c_s^2=\frac{2M^2}{\rho(M+G')},\qquad
\alpha=\omega\sqrt{\frac{\rho(M-G')}{2M^2}}.
$$

These conversions are also given in the [review's Appendix](https://pmc.ncbi.nlm.nih.gov/articles/PMC8495610/). In particular,

$$
\rho c_s^2=\frac{2M^2}{M+G'}.
$$

This is generally different from both $G'$ and $M$ when loss is appreciable. The app's input labeled “Storage / shear G'” means **storage modulus**, not either alternative quantity.

### Loss-related readouts

The remaining formulas in `axisym_properties` are

$$
\tan\delta=\frac{G''}{G'},\qquad
\delta=\arctan\!\left(\frac{G''}{G'}\right),\qquad
\zeta_{\mathrm{eq}}=\frac{G''}{2G'},\qquad
\eta_{\mathrm{eq}}(f)=\frac{G''(f)}{2\pi f}.
$$

- “Loss angle” displays $\delta$ in degrees: $180\delta/\pi$.
- “Damping ratio(eq)” displays $\zeta_{\mathrm{eq}}$ and $100\zeta_{\mathrm{eq}}\%$. It is not a fitted ring-down damping ratio or a classification of the whole phantom's vibration modes.
- “Equivalent eta” has units Pa·s. It is constant for Kelvin–Voigt; it generally varies with frequency for the springpot.
- Attenuation in dB/cm is $\alpha\,20/(100\ln 10)$, using an **amplitude** ratio.

## Circular-source forward model

The following equations describe [axisym_field.m](axisym_field.m). **The particular source profile, spectral solution, display decomposition, and numerical settings are this app's implementation; they are not presented as a solver supplied or validated by Manduca et al.**

### Geometry and boundary conditions

The material is homogeneous, isotropic, linear, and viscoelastic. It fills $z\geq0$. The coaxial circular source imposes normal pressure on the top surface; tangential traction is zero. The side and bottom of the displayed region have an identical continuation of the material, so the solution contains no reflections from those apparent boundaries.

With tension-positive stress, the surface conditions are

$$
\sigma_{rz}(r,0)=0,\qquad \sigma_{zz}(r,0)=-p(r),
$$

where the harmonic pressure amplitude is

$$
p(r)=
\begin{cases}
p_0[1-(r/a)^2]^2,&0\leq r<a,\\
0,&r\geq a.
\end{cases}
$$

Both pressure and radial slope vanish at the rim. Integrating over the disk gives the force amplitude

$$
F_0=2\pi\int_0^a p(r)r\,dr=\frac{\pi p_0 a^2}{3}.
$$

A normal driver excites compressional (P), shear (SV), and free-surface motion in this solution. Driver direction alone does not make the field purely longitudinal. The source is a prescribed **pressure**, not prescribed displacement; membrane dynamics and contact mechanics are absent.

### Wavenumbers and transformed load

In addition to $k_s$, the compressional wavenumber is

$$
k_p=\omega\sqrt{\frac{\rho}{K+4G_c/3}}.
$$

For each real nonnegative transform wavenumber $\kappa$,

$$
q_s=\sqrt{k_s^2-\kappa^2},\qquad
q_p=\sqrt{k_p^2-\kappa^2}.
$$

The code chooses branches with nonnegative imaginary parts so that $e^{iqz}$ decays into the medium for evanescent/attenuating components.

Using the radial Fourier transform normalization implemented in the code,

$$
\widehat p(\kappa)=2\pi\int_0^a p(r)J_0(\kappa r)r\,dr
=16\pi p_0a^2\frac{J_3(\kappa a)}{(\kappa a)^3}.
$$

The zero-wavenumber limit is $\widehat p(0)=\pi p_0a^2/3$. Near zero, the implementation uses the normalized expansion $1-x^2/16+x^4/640$, where $x=\kappa a$, to avoid division by a small number.

### Displacement integrals

Define the spectral quantities

$$
B=k_s^2-2\kappa^2,\qquad
D=B^2+4\kappa^2q_pq_s,
$$

$$
\Phi=\frac{\widehat p B}{G_cD},\qquad
\Psi=\frac{2\kappa q_p\widehat p}{G_cD}.
$$

The SV contributions are

$$
U_r^{SV}(r,z)=\int_0^\infty q_s\Psi e^{iq_sz}J_1(\kappa r)
\frac{\kappa\,d\kappa}{2\pi},
$$

$$
U_z^{SV}(r,z)=\int_0^\infty i\kappa\Psi e^{iq_sz}J_0(\kappa r)
\frac{\kappa\,d\kappa}{2\pi}.
$$

The complete displacement also includes the P contributions:

$$
U_r=U_r^{SV}+\int_0^\infty(-\kappa\Phi)e^{iq_pz}J_1(\kappa r)
\frac{\kappa\,d\kappa}{2\pi},
$$

$$
U_z=U_z^{SV}+\int_0^\infty iq_p\Phi e^{iq_pz}J_0(\kappa r)
\frac{\kappa\,d\kappa}{2\pi}.
$$

Here $J_n$ denotes the Bessel function of the first kind. The implementation approximates these integrals with nonuniform trapezoidal quadrature and a finite cutoff; it is not a finite-element or time-stepping solver.

### What the view selector shows

- **Slow: surface + shear** retains all SV contributions and retains P contributions only where $\kappa>\operatorname{Re}(k_p)$. This is the implemented approximation for the evanescent P band with the selected real bulk modulus. Those contributions are needed for the surface-wave polarization.
- **Shear (SV)** shows the SV potential contribution alone. It is not a rigorous removal of Rayleigh waves.
- Total complex fields are retained as `ur` and `uz` in saved simulations, although total-field display is not offered in the GUI.

The “slow” selector is a spatial wave-component decomposition, not a temporal filter or a model of optical/MRI visibility. Wave components oscillate at the excitation frequencies even when their propagation speeds differ.

## Harmonic and burst excitation

Implementation: [axisym_simulate.m](axisym_simulate.m).

For harmonic excitation, the center pressure is $p_0\cos(2\pi f_0t)$ and the app caches one complex frequency field.

For the short multitone burst, let $t_s=2/f_0$, $T_b=N_c/f_0$, and

$$
w(t)=
\begin{cases}
\sin^2[\pi(t-t_s)/T_b],&t_s\leq t\leq t_s+T_b,\\
0,&\text{otherwise}.
\end{cases}
$$

The initial waveform is

$$
d_0(t)=w(t)\left[\sin(2\pi f_0t)+0.45\sin(2\pi\,1.5f_0t)
+0.25\sin(2\pi\,2f_0t)\right].
$$

The implementation subtracts the sampled mean, uses $N=256$ samples at $f_{\mathrm{synth}}=8f_0$, and retains positive Fourier bins through $2.5f_0$ (80 bins). For the negative-time-exponential convention, coefficients are obtained from the conjugated FFT and normalized so that the reconstructed waveform has unit peak magnitude **on the synthesis samples**. The applied center pressure is $p_0d(t)$.

Snapshots are reconstructed by

$$
u(r,z,t)=\operatorname{Re}\!\left\{\sum_j A_jU(r,z;f_j)e^{-i2\pi f_jt}\right\}.
$$

The DFT synthesis period is $N/f_{\mathrm{synth}}=32/f_0$; the last stored time is $(N-1)/f_{\mathrm{synth}}$. This is a periodic, band-limited burst representation. Band limiting produces small tails, and propagation may overlap adjacent periods. Temporal convergence must be checked before quantitative transient interpretation. Equal peak pressure does not imply equal delivered mechanical energy.

## Attenuation-to-boundary estimate

The “1% shear return” control uses a separate plane-wave estimate; it does not add reflections to the field. With

$$
L=\min(H,R-a),\qquad A_{\mathrm{return}}=e^{-2\alpha L},
$$

the required clearance for a target amplitude ratio $\epsilon$ is

$$
L_{\mathrm{required}}=\frac{-\ln\epsilon}{2\alpha}.
$$

The GUI uses $\epsilon=0.01$. This assumes a unit-reflection shear path of length $2L$, omits spreading and mode conversion, and excludes P/Rayleigh returns. It is not a bound on echoes at every location.

At fixed $G'$, attenuation is not monotonic in $G''$: it peaks at $G''/G'=\sqrt{3}$. [axisym_loss_for_return.m](axisym_loss_for_return.m) checks attainability and solves for the lowest loss modulus on that increasing branch. Clicking the control changes the loss input; **Update fields** applies it.

## Views, sampling, and exports

The side view is a diametric slice: radial displacement changes sign across the axis, while axial displacement is symmetric. Top-view vectors use $u_x=u_r\cos\theta$ and $u_y=u_r\sin\theta$; color shows axial or signed radial displacement at the selected depth. Depth is linearly interpolated.

**Camera samples** uses physical sampling times $t_n=n/f_{\mathrm{camera}}$ and flags aliasing when any retained frequency is at or above $f_{\mathrm{camera}}/2$. At the default 240 fps, the Nyquist frequency is 120 Hz. The default 60 Hz burst retains bins through 150 Hz and therefore triggers the warning. These samples do not model exposure, rolling shutter, tracking noise, or seeing through an opaque phantom.

**MRE phase steps** displays synchronized simulation times without camera quantization. It does not calculate motion-encoding gradients or MR phase. Playback is slowed independently of the physical sampling rate.

**Save** produces `simulation.mat` and `control_panel.png` in a timestamped folder. Standalone users select a destination; MATLAB runs save under `output`. MAT data include configuration, frequency coefficients, complex fields, grids, material metrics, and view settings. Arrows are magnified; auto color scales can differ between views/cases. Use fixed color limits for amplitude comparisons. Saved sessions cannot currently be reopened through the GUI.

## Defaults and numerical checks

Defaults from [axisym_defaults.m](axisym_defaults.m):

| Parameter | Default |
| --- | --- |
| Central frequency | 60 Hz |
| Storage / loss modulus | 3 / 0.3 kPa |
| Density | 1000 kg/m³ |
| Bulk modulus | 2.25 GPa; set in code, not exposed in the GUI |
| Observation diameter / height | 250 / 200 mm |
| Driver diameter | 30 mm |
| Center peak pressure | 10 Pa |
| Material / excitation | Kelvin–Voigt / harmonic |

The observation grid starts at 81 radial by 61 depth points and increases to provide at least eight points per shortest retained shear wavelength. The frequency-grid product must remain below six million points, and the quadrature has a separate limit of fewer than 100,000 wavenumbers. These guards do not guarantee convergence over every input combination.

Run the existing validation from this project folder:

```matlab
if ~isfolder('output'), mkdir('output'); end
report = validate_axisym(true);  % includes GUI callbacks and exports
% report = validate_axisym(false); % numerical checks only
```

Checks cover material conversions, traction residuals, axis symmetry, quadrature refinement, integrated load, source-profile recovery, burst synthesis, and sampling behavior. Passing these checks is not experimental validation or a validation of rigid-container physics.

## Source organization and deployment

| File | Role |
| --- | --- |
| `mre_phantom_app.m` | Interactive controls, rendering, playback, exports |
| `axisym_defaults.m` | Default physical and numerical parameters |
| `axisym_properties.m` | Material models and derived metrics |
| `axisym_field.m` | Circular-load spectral forward solution |
| `axisym_simulate.m` | Frequency synthesis and cached fields |
| `axisym_components.m`, `axisym_snapshot.m` | Component selection and snapshot reconstruction |
| `axisym_recording.m` | Camera sampling and aliasing checks |
| `axisym_loss_for_return.m` | Plane-shear return design estimate |
| `validate_axisym.m` | Numerical and GUI validation |
| `mre_phantom_desktop.m`, `mre_deployment_smoke.m` | Standalone entry point and executable check |
| `build_mre_app.m` | Versioned Windows executable and installer build |

The earlier `run_mre_demo.m` and supporting `mre_*` solver/plot files implement a separate **2D strip-source demo**. The circular-source equations above describe the interactive axisymmetric app, not that older demo.

To build a Windows distribution with MATLAB Compiler:

```matlab
releaseDir = build_mre_app('0.1.0','web');
```

Choose a new version for a changed release. Use `'installer'` instead of `'web'` to bundle Runtime for offline installation. See [release workflow](RELEASE_WORKFLOW.txt). Source edits require rebuilding; they do not update already distributed executables.

## Interpretation limits

The current model excludes heterogeneity, anisotropy, nonlinear/prestressed mechanics, poroelasticity, finite-container reflections, driver hardware dynamics, and MRI acquisition/noise/inversion. Displacement decay in a map combines material attenuation with interference, spreading, and source geometry; it should not be interpreted as a direct viscosity measurement from a single amplitude profile. The implementation is an exploratory simulation and does not establish clinical performance.

## Reference

Manduca A, et al. **MR elastography: Principles, guidelines, and terminology.** *Magnetic Resonance in Medicine*. 2021;85(5):2377–2390. [doi:10.1002/mrm.28627](https://doi.org/10.1002/mrm.28627). [PubMed PMID 33296103](https://pubmed.ncbi.nlm.nih.gov/33296103/) · [Open full text](https://pmc.ncbi.nlm.nih.gov/articles/PMC8495610/).

Use this reference for MRE terminology and background. When reporting results from this app, also identify the software version, source geometry, material model, frequency, parameter values, and numerical settings.
