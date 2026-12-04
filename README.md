# mre-phantom

Mechanical wave field simulation for imaging parameter selection.

An interactive MATLAB application for comparing two homogeneous viscoelastic phantoms under one experimental setup. Version 0.3.6 provides independent storage/loss modulus controls above two synchronized cutaway-cylinder views, with a shared material model, density, geometry and excitation. Defaults remain **Vibrating rigid container** and **Bonded lid**; **Top pressure disk**, Kelvin-Voigt/springpot models and harmonic/multitone excitation are preserved. Each phantom has its own standing-pattern assessment.

**Scope:** this is a mechanical forward simulator for MRE-related exploration. Material properties are inputs; MR acquisition and inversion are not simulated. The top-pressure option uses an observation region in a half-space with no side/bottom reflections. The vibrating-container option instead solves a **finite cylinder**, with gelatin bonded to a vertically translating rigid sidewall and bottom and a bonded lid by default.

## Getting started

### Run in MATLAB

Open this project folder and run:

```matlab
app = mre_phantom_app;
```

The solver and interface use base MATLAB. Development and standalone packaging have been checked with MATLAB R2026a Update 4; compatibility with older releases has not been established.

1. Choose **Vibration method**, then frequency, storage/loss moduli, density, and geometry. Set pressure for the top disk or peak container displacement for the vibrating container.
2. Click **Update fields** after changing physical parameters.
3. Adjust cut depth, phase/time, field component, color scale, or viewing angles without recomputing the frequency-domain fields.
4. Use **Play** for slowed playback and **Save** to export the panel and numerical data.

### Comparing materials and interpreting the cutaway

Set G' and G'' independently above Phantom A and Phantom B. Phantom A starts at G' = 2 kPa and G'' = 0.2 kPa; Phantom B starts at G' = 5 kPa and G'' = 1 kPa. The left panel applies the same experimental settings and material model to both. Click **Update fields** after changing either material or a physical parameter.

**Cut depth from top** selects an interpolated horizontal section in millimeters below the original top. For Vibrating rigid container, solid outlines retain the section through the bottom and dotted outlines show geometry above the cut. For Top pressure disk, solid outlines retain the top through the selected section and dotted outlines show geometry below the cut. The disk view defaults to Shear (SV) at +25 degrees elevation, viewing the upper surface. Negative elevation can be selected to look upward at the cut face. Exposed vertical faces use the actual depth-dependent solution. The front quarter is removed only for visualization: the full physical domain and boundary conditions are unchanged. This is a surface rendering of the axisymmetric solution, not a new 3-D solver.

Both panels share the same time, view angles, displacement component and color limits. **Zero-motion color** switches both between **Black (awave)** and **White (blue-white-red)** without recomputing the fields or rescaling their amplitudes. Black remains the startup choice. The entire 3-D plot background, solid/dotted outlines, axes, labels, titles and colorbar text switch together: white graphics on black for awave, black graphics on white for blue-white-red. Startup cut depth is half the default 200 mm phantom height (100 mm); the top-pressure disk starts at 100 mm diameter. Subsequent geometry edits preserve the selected depth, clamped to the phantom height. The bundled `awave.m` preserves the user's saved table and its original McCracken/Glaser attribution; zero displacement maps to black in awave and white in the alternative map. Automatic limits use a common full-domain spectral amplitude bound across both materials, keeping the scale fixed during playback and depth changes. A radial color means signed radial displacement, not Cartesian horizontal displacement. A bonded boundary can appear black or white according to the chosen palette in the relative frame because its relative displacement is zero.

Material readouts and standing-pattern warnings appear separately beneath each phantom. The equivalent harmonic damping ratio, G''/(2G'), updates immediately when either modulus changes and is shown as a ratio and percentage. Save exports both solutions in the `simulations` cell array; `simulation` remains Phantom A for compatibility. The `view` structure records depth, viewing angles, palette, component and sampling settings. The Python comparison interface and its platform-specific builds are maintained in `python_app/`. Both implementations model homogeneous phantoms; the proposed inclusion extension was cancelled.

**Displacement vectors:** arrows on the horizontal cut show in-plane radial motion; arrows on the exposed vertical faces show radial and axial motion. They follow the selected field/frame and animation phase, independently of the scalar color component. White arrows accompany awave and black arrows accompany blue-white-red. **Vector gain** controls a common magnification for both phantoms (0 hides arrows). Its full-domain spectral bound stays fixed across depth and time; no per-arrow normalization is used. Arrows are magnified for visibility, not drawn at physical scale. Exported `view` settings record vector gain and projection.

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

## Vibrating rigid container: QC phantom excitation

Select **Vibrating rigid container** to represent a table/container driven up and down, for example by a massage gun coupled to the table. The container is an ideal rigid body. Its axial motion is prescribed; the simulation does not calculate the gun–table–container transfer function, impact waveform, rocking, slipping, or loss of table contact. **Container peak motion (um)** is the actual container displacement amplitude, not the massage gun stroke. Use measured motion when quantitative amplitude is needed.

Axial container excitation and shear generation from the cylindrical sidewall are described experimentally by [Arunachalam et al., MRM 2017, DOI 10.1002/mrm.26207](https://doi.org/10.1002/mrm.26207). [Schwartz et al., IEEE TBME 2016, DOI 10.1109/TBME.2016.2527825](https://doi.org/10.1109/TBME.2016.2527825) discusses cylindrical shear fields and end effects. These motivate the geometry; they do not validate this software implementation.

### Finite-cylinder boundary conditions

Coordinates remain $0\leq r\leq R$, $0\leq z\leq H$, with the top at $z=0$. For container displacement amplitude $A$ and time convention $e^{-i\omega t}$:

$$
U_r(R,z)=0,\quad U_z(R,z)=A,\qquad
U_r(r,H)=0,\quad U_z(r,H)=A.
$$

These are no-slip/no-separation bonded conditions: the sidewall provides tangential loading and the bottom supplies axial loading. Axis regularity imposes $U_r(0,z)=0$. The default **Bonded lid** imposes the same displacement as the vibrating container at the top. The alternative **Free surface** imposes zero traction at $z=0$. It is a different physical condition; a lid separated from the gel by air should use **Free surface**.

The vector equation is

$$
\nabla\cdot\boldsymbol\sigma+\rho\omega^2\mathbf U=0,
\qquad
\boldsymbol\sigma=2G_c\operatorname{dev}(\boldsymbol\varepsilon)
+K\operatorname{tr}(\boldsymbol\varepsilon)\mathbf I,
\qquad
\boldsymbol\varepsilon=\tfrac12(\nabla\mathbf U+\nabla\mathbf U^T).
$$

Both radial and axial displacements are solved. The finite model includes compressional response, shear, free-surface response, reflections, and interference; it does not make a P/S decomposition.

### Standing patterns and reducing reverberation

Continuous harmonic excitation of the entire cylindrical wall produces coherent converging waves. In a finite bonded cylinder, these coexist with returning waves and end effects. A low-loss material can therefore show a standing or partly standing pattern. Changing the display frame does not remove this interference. The cylindrical solutions and finite-length effects discussed by [Schwartz et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC5097039/) provide relevant background.

Geometry affects resonances and modal shapes; it does **not** replace the material shear wavenumber. The app reports **Material shear lambda**, calculated from

$$
k_s=\omega\sqrt{\rho/(G'-iG'')},\qquad
\lambda_s=\frac{2\pi}{\operatorname{Re} k_s},\qquad
\alpha_s=\operatorname{Im} k_s.
$$

This depends on both moduli and density as well as frequency. Do not interpret spacing between stationary rings as this wavelength or use it alone to infer stiffness. Finite-height displacement also contains compressional motion; translation subtraction is not shear isolation.

The bottom panel automatically assesses the calculated field after **Update fields**. An amber warning indicates a substantial **standing-like signature (heuristic)** and suggests increasing loss modulus or changing phantom diameter/height. It never changes material or geometry automatically. Changing parameters invalidates the previous assessment until recalculation. A negative or inconclusive result does not rule out interference.

The same panel is available in **Top pressure disk** mode. Its suggestions refer to loss modulus and pressure-disk diameter. That half-space model has no side/bottom wall reflections; phantom dimensions change the observation region only. A standing-like signature there can reflect coherent wave-component superposition or near-field structure, not a measured wall echo. Neither mode automatically adjusts parameters.

[axisym_interference.m](axisym_interference.m) examines axial container-relative phasors for the container, or slow axial (surface + shear) phasors for the top disk, in the interior ($0.1R$ to $0.9R$, $0.25H$ to $0.75H$). Each depth slice's radial weighted mean is removed **for assessment only**. With radial weights $w=r$, the phase-rigidity statistic is

$$
Q=\frac{|\sum w U_z^2|}{\sum w |U_z|^2}.
$$

The heuristic requires $Q\geq0.7$, at least two radial sign changes in the median interior slice after common-phase rotation, and an assessed radial span of at least one material wavelength. Samples below 10% of each profile's peak are excluded from the sign-change count. Motion at or below $10^{-10}$ of container amplitude (container mode) or the full slow-field peak (top-disk mode) is considered numerically negligible. The assessed field is fixed independently of the display selector and identified in the saved assessment. For bursts, only bins with drive power at least 10% of the strongest bin are assessed; the warning requires qualifying bins to contribute at least half of the assessed, drive-weighted displacement energy. These are exploratory thresholds, not validated sensitivity/specificity or reflected-energy measurements. Results are saved in `simulation.interference` (within the exported simulation struct).

The metric can miss localized interference, strong attenuation can concentrate the field, and compressional or quasistatic spatial patterns can affect it. It is not a shear isolation or stiffness inversion. Analytic standing, traveling and mixed-wave tests check the implementation. The separate boundary-panel value $\exp(-2\alpha_s R)$ remains only a nominal plane-shear attenuation factor, not the warning criterion. Higher loss changes phase speed/wavelength and reduces useful signal. Changing geometry shifts resonances and may improve or worsen a particular field; recalculate and compare. Use measured parameters when representing an actual phantom.

For a physical QC phantom, a mid-height slice away from the ends can help assess radial waves, but is not guaranteed free of end effects. Short bursts can help distinguish arrivals when propagation times are separated; the existing multitone synthesis is periodic and is not a validated reflection-free first-arrival experiment. The app retains the full finite-boundary solution. A perfectly one-way converging harmonic field through the axis would require changing the physical model, for example by adding an absorbing core; it cannot simply be imposed on this homogeneous bonded cylinder.

### Discretization and moving frame

[container_mesh.m](container_mesh.m) assembles axisymmetric bilinear quadrilateral elements using the $2\pi r$ volume weight, 2-by-2 Gauss quadrature, consistent mass, and element-averaged volumetric strain (B-bar) to reduce near-incompressible locking. Deviatoric strain retains full quadrature. This uses only base MATLAB; no PDE Toolbox is needed. For background on mean-dilatation correction, see [MOOSE's B-bar description](https://mooseframework.inl.gov/modules/solid_mechanics/VolumetricLocking.html).

Writing the displacement as $\mathbf U=\mathbf W+A\mathbf e_z$, [container_field.m](container_field.m) solves

$$
\left(G_c\mathbf K_{\mathrm{dev}}+K\mathbf K_{\mathrm{vol}}
-\rho\omega^2\mathbf M\right)\mathbf W
=\rho\omega^2\mathbf M A\mathbf e_z
$$

on unconstrained degrees of freedom, with $\mathbf W=0$ at the bonded faces. The matrices exclude their material coefficients. The relative and laboratory frames are:

- **Container: relative**: $\mathbf W$, subtracting instantaneous rigid container translation. This is the default view for the new mode.
- **Container: laboratory**: $\mathbf U$, including rigid translation.

Subtracting translation is not a shear-wave filter. A nearly incompressible gel with a driven bottom can move largely as a rigid body; small relative fields, finite-height effects, damping, and resonances affect ring contrast. Auto scaling makes small fields visible but does not amplify the saved physical values. Check the colorbar units before interpreting amplitude. A depth-independent infinite-cylinder formula such as $A J_0(k_sr)/J_0(k_sR)$ is useful as an idealized shear benchmark, but does not enforce this finite model's driven bottom and free top.

Both comparison panels default to axial displacement. Geometry is drawn at rest; color shows displacement rather than deforming the plotted boundary. The retained portion has solid outlines; the omitted portion has dotted outlines. The drive graph reports container displacement. Disk diameter and pressure are inactive.

Harmonic motion uses $A\cos(2\pi f_0t)$. Burst mode applies the normalized waveform described below to container displacement rather than pressure. The waveform is an idealized commanded motion, not a measured massage-gun signal. The finite mesh uses at least 18 points per shortest retained shear wavelength, with a 60,000-node limit; broadband calculations can be slower than the original solver. Near resonances or very low loss, check refinement before quantitative use.

## Circular-source forward model (Top pressure disk)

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

For harmonic excitation, the top-disk center pressure is $p_0\cos(2\pi f_0t)$, or the container displacement is $A\cos(2\pi f_0t)$, and the app caches one complex frequency field.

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

For **Top pressure disk only**, the boundary readout uses a separate plane-wave estimate; it does not add reflections to the field. With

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

The cutaway maps the axisymmetric solution onto a horizontal depth slice, exposed radial sections, and the remaining outer wall. Colors show axial or signed radial displacement consistently on every face; radial color does not reverse with Cartesian orientation. Depth is linearly interpolated. Container-mode exported fields `ur`/`uz` are laboratory-frame complex amplitudes; `relativez` subtracts container motion, and `view.component` records the displayed frame. Both materials are exported in `simulations`; the legacy `simulation` variable contains Phantom A.

**Camera samples** uses physical sampling times $t_n=n/f_{\mathrm{camera}}$ and flags aliasing when any retained frequency is at or above $f_{\mathrm{camera}}/2$. At the default 240 fps, the Nyquist frequency is 120 Hz. The default 60 Hz burst retains bins through 150 Hz and therefore triggers the warning. These samples do not model exposure, rolling shutter, tracking noise, or seeing through an opaque phantom.

**MRE phase steps** (the default) displays synchronized simulation times without camera quantization. It does not calculate motion-encoding gradients or MR phase. Playback is slowed independently of the physical sampling rate.

**Save** produces `simulation.mat` and `control_panel.png` in a timestamped folder. Standalone users select a destination; MATLAB runs save under `output`. MAT data include configuration, frequency coefficients, complex fields, grids, material metrics, and view settings. Arrows are magnified; auto color scales can differ between views/cases. Use fixed color limits for amplitude comparisons. Saved sessions cannot currently be reopened through the GUI.

## Defaults and numerical checks

Defaults from [axisym_defaults.m](axisym_defaults.m) and the comparison GUI:

| Parameter | Default |
| --- | --- |
| Central frequency | 60 Hz |
| Phantom A storage / loss modulus | 2 / 0.2 kPa |
| Phantom B storage / loss modulus | 5 / 1 kPa |
| Density | 1000 kg/m³ |
| Bulk modulus | 2.25 GPa; set in code, not exposed in the GUI |
| Observation diameter / height | 250 / 200 mm |
| Driver diameter | 100 mm |
| Initial cut depth | 100 mm (middle of the default phantom) |
| Center peak pressure | 10 Pa |
| Vibration method | Vibrating rigid container |
| Container peak displacement / top | 10 um / bonded lid |
| Material / excitation | Kelvin–Voigt / harmonic |

The observation grid starts at 81 radial by 61 depth points and increases to provide at least eight points per shortest retained shear wavelength. The frequency-grid product must remain below six million points, and the quadrature has a separate limit of fewer than 100,000 wavenumbers. These guards do not guarantee convergence over every input combination.

Run the existing validation from this project folder:

```matlab
if ~isfolder('output'), mkdir('output'); end
report = validate_axisym(true);  % includes GUI callbacks and exports
containerReport = validate_container(true); % finite-cylinder mechanics and GUI
% report = validate_axisym(false); % numerical checks only
```

The original tests cover material conversions, traction residuals, axis symmetry, quadrature refinement, integrated load, source-profile recovery, burst synthesis, and sampling. Container tests additionally check mass/strain integration, an independently specified Bessel shear solution, bonded boundary displacements, amplitude linearity, positive dissipation, the low-frequency rigid-motion limit, relative-field mesh convergence, and mode switching. Passing these tests is numerical verification, not experimental validation of the physical phantom or massage-gun coupling.

## Source organization and deployment

| File | Role |
| --- | --- |
| `mre_phantom_app.m` | Interactive controls, rendering, playback, exports |
| `axisym_defaults.m` | Default physical and numerical parameters |
| `axisym_properties.m` | Material models and derived metrics |
| `axisym_field.m` | Circular-load spectral forward solution |
| `container_mesh.m`, `container_field.m` | Finite-cylinder B-bar assembly and prescribed-container response |
| `axisym_simulate.m` | Frequency synthesis and cached fields |
| `axisym_components.m`, `axisym_snapshot.m` | Component selection and snapshot reconstruction |
| `axisym_recording.m` | Camera sampling and aliasing checks |
| `axisym_loss_for_return.m` | Plane-shear return design estimate |
| `validate_axisym.m` | Numerical and GUI validation |
| `validate_container.m` | Finite-cylinder mechanics and GUI validation |
| `mre_phantom_desktop.m`, `mre_deployment_smoke.m` | Standalone entry point and executable check |
| `build_mre_app.m` | Versioned Windows executable and installer build |

The earlier `run_mre_demo.m` and supporting `mre_*` solver/plot files implement a separate **2D strip-source demo**. The circular-source equations above describe the interactive axisymmetric app, not that older demo.

To build a Windows distribution with MATLAB Compiler:

```matlab
releaseDir = build_mre_app('0.3.6','web');
```

Choose a new version for a changed release. Use `'installer'` instead of `'web'` to bundle Runtime for offline installation. See [release workflow](RELEASE_WORKFLOW.txt). Source edits require rebuilding; they do not update already distributed executables.

## Interpretation limits

Both modes exclude heterogeneity, anisotropy, nonlinear/prestressed mechanics, poroelasticity, driver/table hardware dynamics, and MRI acquisition/noise/inversion. Top pressure disk excludes side/bottom reflections; Vibrating rigid container includes finite-boundary response under its bonded conditions. Neither models slipping adhesion or container flexibility. Displacement decay combines attenuation with interference, spreading, and geometry; it should not be interpreted as a direct viscosity measurement from a single amplitude profile. The implementation is an exploratory simulation and does not establish clinical performance.

## Reference

Manduca A, et al. **MR elastography: Principles, guidelines, and terminology.** *Magnetic Resonance in Medicine*. 2021;85(5):2377–2390. [doi:10.1002/mrm.28627](https://doi.org/10.1002/mrm.28627). [PubMed PMID 33296103](https://pubmed.ncbi.nlm.nih.gov/33296103/) · [Open full text](https://pmc.ncbi.nlm.nih.gov/articles/PMC8495610/).

Use this reference for MRE terminology and background. When reporting results from this app, also identify the software version, source geometry, material model, frequency, parameter values, and numerical settings.


