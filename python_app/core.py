"""Python translation of MATLAB MRE Phantom 0.2.4. SI units; exp(-i omega t).

No MATLAB runtime, toolbox or engine is used. Validation against MATLAB is
required before distributing a build; see validate.py and export_reference.m.
"""
from dataclasses import dataclass, asdict, replace
from types import SimpleNamespace as NS
import json
from pathlib import Path
import numpy as np
from scipy import sparse, special
from scipy.sparse.linalg import spsolve
from scipy.interpolate import interp1d

VERSION = "0.1.0"
CONTAINER = "Vibrating rigid container"
TOP = "Top pressure disk"


@dataclass
class Config:
    f0: float = 60
    Gp: float = 3000
    Gpp: float = 300
    rho: float = 1000
    bulk: float = 2.25e9
    radius: float = .125
    height: float = .20
    sourceRadius: float = .015
    pressure: float = 10
    nr: int = 81
    nz: int = 61
    refinement: int = 1
    model: str = "Kelvin-Voigt"
    excitation: str = "Harmonic"
    burstCycles: float = 4
    sourceMode: str = CONTAINER
    containerAmplitude: float = 10e-6
    containerTop: str = "Bonded lid"
    containerPointsPerWavelength: int = 12

    def validate(self):
        positive = (self.f0, self.Gp, self.Gpp, self.rho, self.bulk,
                    self.radius, self.height, self.containerAmplitude)
        if not all(np.isfinite(v) and v > 0 for v in positive):
            raise ValueError("Frequency, moduli, density, geometry and motion must be positive and finite.")
        if self.nr < 3 or self.nz < 3 or self.refinement < 1:
            raise ValueError("Invalid numerical mesh/refinement.")
        if self.sourceMode not in (CONTAINER, TOP):
            raise ValueError("Unknown vibration method.")
        if self.containerTop not in ("Bonded lid", "Free surface"):
            raise ValueError("Unknown top boundary.")
        if self.model not in ("Kelvin-Voigt", "Springpot"):
            raise ValueError("Unknown material model.")
        if self.excitation not in ("Harmonic", "Short multitone burst"):
            raise ValueError("Unknown excitation.")
        if not 1 <= self.burstCycles <= 12:
            raise ValueError("Burst length must be 1–12 cycles.")
        if self.sourceMode == TOP and not (0 < self.sourceRadius < self.radius and self.pressure > 0):
            raise ValueError("The pressure disk must fit inside the observation region, with positive pressure.")


def properties(c, f=None):
    f = np.asarray(c.f0 if f is None else f, dtype=float)
    if c.model == "Kelvin-Voigt":
        g = c.Gp - 1j * c.Gpp * f / c.f0
    elif c.model == "Springpot":
        a = 2 / np.pi * np.arctan(c.Gpp / c.Gp)
        g = c.Gp / np.cos(np.pi*a/2) * (-1j*f/c.f0)**a
    else:
        raise ValueError("Unknown material model")
    k = 2*np.pi*f*np.sqrt(c.rho/g)
    alpha = k.imag
    tangent = -g.imag/g.real
    clearance = min(c.height, c.radius-c.sourceRadius)
    p = NS(G=g, k=k, alpha=alpha, speed=2*np.pi*f/k.real,
           wavelength=2*np.pi/k.real, decayLength=1/alpha,
           lossTangent=tangent, dampingRatio=tangent/2,
           lossAngle=np.arctan(tangent)*180/np.pi,
           viscosity=-g.imag/(2*np.pi*f), clearance=clearance,
           roundTrip=np.exp(-2*alpha*clearance), requiredClearance=np.log(100)/(2*alpha))
    if c.sourceMode == CONTAINER:
        p.clearance = np.nan
        p.roundTrip = np.full_like(alpha, np.nan)
        p.requiredClearance = np.full_like(alpha, np.nan)
    return p


def colon(start, step, stop):
    """MATLAB-style positive colon, excluding the next point after stop."""
    count = max(0, int(np.floor((stop-start)/step + 1e-12))+1)
    return start + np.arange(count)*step


def disk_field(c, f):
    p = properties(c, f)
    g, ks = p.G, p.k
    kp = 2*np.pi*f*np.sqrt(c.rho/(c.bulk+4*g/3))
    r, z = np.linspace(0,c.radius,c.nr), np.linspace(0,c.height,c.nz)
    kmax = max(120/c.sourceRadius,4*abs(ks))*c.refinement
    dk = min(np.pi/(8*max(c.radius,c.height)),max(ks.real/45,.5))/c.refinement
    fine_step = max(ks.imag/8,1e-12)/c.refinement
    if .65*ks.real/fine_step + np.floor(kmax/dk)+1 >= 100000:
        raise ValueError("Loss is too low for interactive quadrature. Increase loss modulus.")
    k = np.unique(np.concatenate((colon(0,dk,kmax),
        colon(max(0,.75*ks.real),fine_step,min(kmax,1.4*ks.real)),
        np.linspace(0,max(5*abs(kp),dk),101*c.refinement),[kmax])))
    if len(k) >= 100000:
        raise ValueError("Quadrature limit exceeded; increase loss modulus.")
    qs, qp = np.sqrt(ks**2-k*k+0j), np.sqrt(kp**2-k*k+0j)
    qs[qs.imag<0] *= -1
    qp[qp.imag<0] *= -1
    x = k*c.sourceRadius
    shape = np.empty_like(x)
    small = np.abs(x)<.01
    shape[small] = 1-x[small]**2/16+x[small]**4/640
    shape[~small] = 48*special.jv(3,x[~small])/x[~small]**3
    pressure = np.pi*c.pressure*c.sourceRadius**2/3*shape
    b = ks**2-2*k*k
    denom = b*b+4*k*k*qp*qs
    phi, psi = pressure*b/(g*denom), 2*k*qp*pressure/(g*denom)
    ep, es = np.exp(1j*z[:,None]*qp), np.exp(1j*z[:,None]*qs)
    wk = np.concatenate(([k[1]-k[0]],k[2:]-k[:-2],[k[-1]-k[-2]]))/2
    w = wk*k/(2*np.pi)
    j0, j1 = special.jv(0,k[:,None]*r), special.jv(1,k[:,None]*r)
    sr = (qs*psi*es*w) @ j1
    sz = (1j*k*psi*es*w) @ j0
    pr, pz = -k*phi*ep*w, 1j*qp*phi*ep*w
    evan = k > kp.real
    ur, uz = sr+pr@j1, sz+pz@j0
    slowr, slowz = sr+(pr*evan)@j1, sz+(pz*evan)@j0
    tx, tz = g*(-2*k*qp*phi+b*psi), -g*(b*phi+2*k*qs*psi)
    return NS(r=r,z=z,ur=ur,uz=uz,sr=sr,sz=sz,slowr=slowr,slowz=slowz,
              fastPr=ur-slowr,fastPz=uz-slowz,properties=p,points=len(k),
              tractionResidual=max(np.max(abs(tx)),np.max(abs(tz+pressure)))/np.max(abs(pressure)),
              surfacePressure=(pressure*w)@j0,
              targetPressure=c.pressure*np.maximum(0,1-(r/c.sourceRadius)**2)**2)


def container_mesh(c):
    n = c.nr*c.nz
    if n > 40000:
        raise ValueError("Container mesh exceeds 40,000 nodes.")
    r, z = np.linspace(0,c.radius,c.nr), np.linspace(0,c.height,c.nz)
    dr, dz = r[1]-r[0], z[1]-z[0]
    dev = np.diag([2.,2.,2.,1.]); dev[:3,:3] -= 2/3
    ii, jj, dd, vv, mm = [], [], [], [], []
    for ir in range(c.nr-1):
        kd, mass, bvol, volume = np.zeros((8,8)), np.zeros((8,8)), np.zeros(8), 0.
        for xi in (-1/np.sqrt(3),1/np.sqrt(3)):
            for eta in (-1/np.sqrt(3),1/np.sqrt(3)):
                shape = np.array([(1-xi)*(1-eta),(1+xi)*(1-eta),(1+xi)*(1+eta),(1-xi)*(1+eta)])/4
                nr = np.array([-(1-eta),1-eta,1+eta,-(1+eta)])/(2*dr)
                nz = np.array([-(1-xi),-(1+xi),1+xi,1-xi])/(2*dz)
                rq = r[ir]+(xi+1)*dr/2
                b, nv = np.zeros((4,8)), np.zeros((2,8))
                b[0,::2], b[1,1::2], b[2,::2] = nr, nz, shape/rq
                b[3,::2], b[3,1::2] = nz, nr
                nv[0,::2], nv[1,1::2] = shape, shape
                weight = 2*np.pi*rq*dr*dz/4
                kd += b.T@dev@b*weight
                mass += nv.T@nv*weight
                bvol += b[:3].sum(axis=0)*weight
                volume += weight
        kv = np.outer(bvol,bvol)/volume
        iz = np.arange(c.nz-1)
        nodes = np.column_stack((iz+ir*c.nz,iz+(ir+1)*c.nz,iz+1+(ir+1)*c.nz,iz+1+ir*c.nz))
        dofs = np.stack((2*nodes,2*nodes+1),axis=2).reshape(-1,8)
        ii.append(np.repeat(dofs,8,axis=1).ravel())
        jj.append(np.tile(dofs,(1,8)).ravel())
        dd.append(np.tile(kd.ravel(),c.nz-1))
        vv.append(np.tile(kv.ravel(),c.nz-1))
        mm.append(np.tile(mass.ravel(),c.nz-1))
    rows, cols = np.concatenate(ii), np.concatenate(jj)
    def matrix(values):
        return sparse.coo_matrix((np.concatenate(values),(rows,cols)),shape=(2*n,2*n)).tocsc()
    bonded = np.union1d((c.nr-1)*c.nz+np.arange(c.nz),np.arange(c.nz-1,n,c.nz))
    if c.containerTop == "Bonded lid":
        bonded = np.union1d(bonded,np.arange(0,n,c.nz))
    fixed = np.unique(np.concatenate((2*bonded,2*bonded+1,2*np.arange(c.nz))))
    translation = np.zeros(2*n); translation[1::2] = 1
    return NS(Kd=matrix(dd),Kv=matrix(vv),M=matrix(mm),r=r,z=z,bonded=bonded,
              fixed=fixed,free=np.setdiff1d(np.arange(2*n),fixed),translation=translation,
              solver="Axisymmetric Q1 B-bar, consistent mass, 2x2 Gauss")


def container_field(c, f, mesh=None):
    m = container_mesh(c) if mesh is None else mesh
    p = properties(c,f); omega = 2*np.pi*f
    d = p.G*m.Kd+c.bulk*m.Kv-c.rho*omega**2*m.M
    force = c.rho*omega**2*c.containerAmplitude*(m.M@m.translation)
    w = np.zeros(force.size,complex)
    df = d[m.free,:][:,m.free]
    w[m.free] = spsolve(df,force[m.free])
    if not np.isfinite(w).all():
        raise ValueError("Container solve failed; revise geometry, frequency or loss.")
    u = w+c.containerAmplitude*m.translation
    reshape = lambda a: a.reshape((len(m.z),len(m.r)),order="F")
    return NS(r=m.r,z=m.z,ur=reshape(u[::2]),uz=reshape(u[1::2]),relativez=reshape(w[1::2]),
              properties=p,solver=m.solver,
              relativeResidual=np.linalg.norm(df@w[m.free]-force[m.free])/max(np.linalg.norm(force[m.free]),np.finfo(float).tiny),
              dissipatedPower=omega*(-p.G.imag)*np.vdot(w,m.Kd@w).real/2)


def simulate(config, progress=None):
    c = replace(config); c.validate()
    if c.excitation == "Harmonic":
        frequency, coefficient = np.array([c.f0]), np.array([1.+0j])
        drive_time = np.linspace(0,1/c.f0,129)
        drive, duration = np.cos(2*np.pi*c.f0*drive_time), 1/c.f0
    else:
        n, fs = 256, 8*c.f0
        t = np.arange(n)/fs
        a = (t-2/c.f0)/(c.burstCycles/c.f0)
        env = np.where((a>=0)&(a<=1),np.sin(np.pi*a)**2,0)
        drive = env*(np.sin(2*np.pi*c.f0*t)+.45*np.sin(2*np.pi*1.5*c.f0*t)+.25*np.sin(2*np.pi*2*c.f0*t))
        spectrum = np.conj(np.fft.fft(drive-drive.mean()))/n
        f = np.arange(n)*fs/n; bins = (f>0)&(f<=2.5*c.f0)
        frequency, coefficient = f[bins], 2*spectrum[bins]
        drive = np.real(np.exp(-2j*np.pi*t[:,None]*frequency)@coefficient)
        peak = np.max(abs(drive)); coefficient /= peak; drive /= peak
        drive_time, duration = t, t[-1]
    container = c.sourceMode == CONTAINER
    spacing = np.min(properties(c,frequency).wavelength)/(c.containerPointsPerWavelength if container else 8)
    c.nr = max(c.nr,int(np.ceil(c.radius/spacing))+1)
    c.nz = max(c.nz,int(np.ceil(c.height/spacing))+1)
    if c.nr*c.nz*frequency.size >= 6e6:
        raise ValueError("Interactive memory limit exceeded; reduce frequency or phantom dimensions.")
    s = NS(config=c,frequency=frequency,coefficient=coefficient,driveTime=drive_time,drive=drive,duration=duration)
    names = ["ur","uz"] + (["relativez"] if container else ["sr","sz","slowr","slowz"])
    for name in names:
        setattr(s,name,np.empty((c.nz,c.nr,frequency.size),complex))
    if progress: progress(0,len(frequency))
    mesh = container_mesh(c) if container else None
    if container:
        s.relativeResidual = np.zeros(len(frequency)); s.dissipatedPower = np.zeros(len(frequency))
        s.containerDisplacement = np.full(len(frequency),c.containerAmplitude); s.solver = mesh.solver
    for j,f in enumerate(frequency):
        if progress: progress(j+1,len(frequency))
        h = container_field(c,f,mesh) if container else disk_field(c,f)
        for name in names: getattr(s,name)[:,:,j] = getattr(h,name)
        if container:
            s.relativeResidual[j],s.dissipatedPower[j] = h.relativeResidual,h.dissipatedPower
    s.r,s.z,s.properties = h.r,h.z,properties(c)
    s.interference = interference(s)
    return s


def components(s, component):
    names = {"Container: laboratory":("ur","uz"), "Container: relative":("ur","relativez"),
             "Slow: surface + shear":("slowr","slowz"), "Shear (SV)":("sr","sz"), "Total":("ur","uz")}
    a,b = names[component]
    return getattr(s,a),getattr(s,b)


def snapshot(s, t, depth, component):
    phase = s.coefficient*np.exp(-2j*np.pi*s.frequency*t)
    ar,az = components(s,component)
    ur,uz = np.real(ar@phase),np.real(az@phase)
    depth = np.clip(depth,0,s.z[-1])
    return NS(ur=ur,uz=uz,depth=depth,
              topRadial=interp1d(s.z,ur,axis=0)(depth),topAxial=interp1d(s.z,uz,axis=0)(depth),
              sideX=np.r_[-s.r[:0:-1],s.r],sideHorizontal=np.c_[-ur[:,:0:-1],ur],sideAxial=np.c_[uz[:,:0:-1],uz])


def recording(s, fps, mode, requested):
    if not 1<=fps<=240: raise ValueError("Recording rate must be 1–240 fps")
    camera = mode == "Camera samples"
    duration = max(.2,4/s.config.f0) if camera and s.config.excitation=="Harmonic" else s.duration
    times = np.arange(int(np.floor(duration*fps))+1)/fps
    t = times[int(np.clip(np.floor(requested*fps+.5),0,len(times)-1))] if camera else np.clip(requested,0,duration)
    return NS(camera=camera,fps=fps,duration=duration,times=times,time=t,
              nyquist=fps/2,maxFrequency=max(s.frequency),aliasRisk=max(s.frequency)>=fps/2,
              samplesPerCentralCycle=fps/s.config.f0)


def interference(s):
    c = s.config
    container = c.sourceMode==CONTAINER
    field = s.relativez if container else s.slowz
    scale = c.containerAmplitude if container else np.max(abs(field))
    d = dict(assessed=False,warning=False,standingFraction=np.nan,phaseRigidity=[],nodeCount=[],frequency=s.frequency,
             field="Container-relative axial displacement" if container else "Top-disk slow axial displacement (surface + shear)")
    ir = np.flatnonzero((s.r>=.1*c.radius)&(s.r<=.9*c.radius))
    iz = np.flatnonzero((s.z>=.25*c.height)&(s.z<=.75*c.height))
    if len(ir)<8 or len(iz)<3: return d
    weights = np.broadcast_to(s.r[ir],(len(iz),len(ir)))
    power = abs(s.coefficient)**2; energy=np.zeros_like(power); flagged=np.zeros(len(power),bool)
    d["phaseRigidity"] = np.full(len(power),np.nan); d["nodeCount"] = np.zeros(len(power))
    for j in np.flatnonzero(power>=.1*max(power)):
        if s.r[ir[-1]]-s.r[ir[0]] < properties(c,s.frequency[j]).wavelength: continue
        u = field[:,:,j][np.ix_(iz,ir)].copy()
        u -= (weights*u).sum(axis=1,keepdims=True)/weights.sum(axis=1,keepdims=True)
        if np.max(abs(u))<=1e-10*scale: continue
        e,q = np.sum(weights*abs(u)**2),np.sum(weights*u**2)
        d["phaseRigidity"][j] = min(1,abs(q)/e)
        v = np.real(u*np.exp(-.5j*np.angle(q)))
        counts = []
        for row in v:
            row = row[abs(row)>.1*np.max(abs(row))]
            counts.append(np.count_nonzero(np.diff(np.sign(row))))
        d["nodeCount"][j] = np.median(counts)
        energy[j] = power[j]*e
        flagged[j] = d["phaseRigidity"][j]>=.7 and d["nodeCount"][j]>=2
    if energy.sum()>0:
        d.update(assessed=True,standingFraction=float(energy[flagged].sum()/energy.sum()))
        d["warning"] = d["standingFraction"]>=.5
    return d


def jsonable(value):
    if isinstance(value,dict): return {k:jsonable(v) for k,v in value.items()}
    if isinstance(value,np.ndarray): return jsonable(value.tolist())
    if isinstance(value,list): return [jsonable(v) for v in value]
    if isinstance(value,np.generic): return jsonable(value.item())
    if isinstance(value,float) and not np.isfinite(value): return None
    return value


def save_simulation(s, folder, view=None):
    """Portable NPZ + JSON, and MATLAB-compatible MAT data, without pickle."""
    from scipy.io import savemat
    folder = Path(folder); folder.mkdir(parents=True,exist_ok=True)
    arrays = {k:v for k,v in vars(s).items() if isinstance(v,np.ndarray)}
    np.savez_compressed(folder/"simulation.npz",**arrays)
    metadata = dict(version=VERSION,matlabReference="0.2.4",config=asdict(s.config),duration=s.duration,
                    view=view or {},interference=s.interference)
    (folder/"settings.json").write_text(json.dumps(jsonable(metadata),indent=2),encoding="utf-8")
    savemat(folder/"simulation.mat",dict(simulation=dict(**arrays,config=asdict(s.config),
            duration=s.duration,properties=vars(s.properties),interference=s.interference),view=view or {}),do_compression=True)
