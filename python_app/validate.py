"""Meaningful mechanics checks and full-field independent MATLAB comparison."""
import argparse
import json
from dataclasses import fields, replace
from pathlib import Path
from types import SimpleNamespace as NS
import numpy as np
from scipy.io import loadmat
from scipy.special import jv
from scipy.sparse.linalg import spsolve
from threadpoolctl import threadpool_limits
from core import Config, CONTAINER, TOP, properties, container_mesh, container_field, simulate, snapshot, recording, interference


def mechanics():
    c=Config(radius=.04,height=.06,nr=31,nz=41,Gpp=600,containerTop="Free surface")
    m=container_mesh(c); t=m.translation; volume=np.pi*c.radius**2*c.height
    assert abs(t@m.M@t/volume-1)<1e-12
    assert np.linalg.norm(m.Kd@t)<1e-12*np.linalg.norm(m.Kd.data)
    h=container_field(c,c.f0,m)
    assert h.relativeResidual<1e-6 and h.dissipatedPower>0
    assert np.max(abs(h.relativez[:,-1]))==0 and np.max(abs(h.relativez[-1,:]))==0
    h2=container_field(replace(c,containerAmplitude=2*c.containerAmplitude),c.f0,m)
    assert np.linalg.norm(h2.relativez-2*h.relativez)/np.linalg.norm(h.relativez)<1e-10
    fine=container_field(replace(c,nr=2*c.nr-1,nz=2*c.nz-1),c.f0)
    refine=np.linalg.norm(h.relativez-fine.relativez[::2,::2])/np.linalg.norm(fine.relativez[::2,::2])
    assert refine<.08
    # Bessel antiplane solution with analytical end profiles (test only).
    cb=replace(c,nr=81,nz=9); mb=container_mesh(cb); p=properties(cb)
    rb=np.broadcast_to(mb.r,(cb.nz,cb.nr))
    exact=cb.containerAmplitude*jv(0,p.k*rb)/jv(0,p.k*cb.radius)
    u=np.zeros(2*cb.nr*cb.nz,complex); u[1::2]=exact.ravel(order="F")
    ends=np.union1d(np.arange(0,cb.nr*cb.nz,cb.nz),np.arange(cb.nz-1,cb.nr*cb.nz,cb.nz))
    fixed=np.union1d(mb.fixed,np.r_[2*ends,2*ends+1]); free=np.setdiff1d(np.arange(len(u)),fixed)
    d=p.G*mb.Kd+cb.bulk*mb.Kv-cb.rho*(2*np.pi*cb.f0)**2*mb.M
    u[free]=spsolve(d[free,:][:,free],-d[free,:][:,fixed]@u[fixed])
    bessel=np.linalg.norm(u[1::2]-exact.ravel(order="F"))/np.linalg.norm(exact)
    assert bessel<.01
    # Ideal spatial phasors distinguish traveling vs standing-like patterns.
    ci=replace(c,radius=.2); r=np.linspace(0,.2,401); z=np.linspace(0,.06,21)
    k=properties(ci).k.real
    s=NS(config=ci,r=r,z=z,frequency=np.array([ci.f0]),coefficient=np.array([1.]))
    for mode in (CONTAINER,TOP):
        s.config=replace(ci,sourceMode=mode)
        for wave,expect in ((np.cos(k*r)*np.exp(.73j),True),(np.exp(1j*k*r),False)):
            data=np.broadcast_to(wave[None,:,None],(len(z),len(r),1)).copy()*ci.containerAmplitude
            s.relativez=data; s.slowz=data
            assert interference(s)["warning"]==expect
    return dict(besselError=bessel,refinementError=refine,relativeResidual=h.relativeResidual)


def compare(folder):
    files=sorted(Path(folder).glob("*.mat"))
    if len(files)!=9: raise AssertionError("Expected all nine independent MATLAB reference cases")
    result={}
    for path in files:
        ref=loadmat(path,simplify_cells=True)
        config=json.loads(ref["config_json"])
        c=Config(**{k:v for k,v in config.items() if k in {f.name for f in fields(Config)}})
        c.nr=int(c.nr); c.nz=int(c.nz); c.refinement=int(c.refinement)
        s=simulate(c); expected=ref["s"]
        tolerance=1e-5 if c.sourceMode==CONTAINER else 1e-8
        errors={}
        for key in ("ur","uz","relativez","sr","sz","slowr","slowz"):
            if key not in expected: continue
            actual=getattr(s,key); target=np.asarray(expected[key])
            if target.ndim==2: target=target[:,:,None]
            assert actual.shape==target.shape,(path.name,key,actual.shape,target.shape)
            error=float(np.linalg.norm((actual-target).ravel())/max(np.linalg.norm(target.ravel()),np.finfo(float).tiny))
            assert error<tolerance,(path.name,key,error,tolerance)
            errors[key]=error
        for key in ("frequency","coefficient","driveTime","drive","r","z"):
            np.testing.assert_allclose(np.ravel(getattr(s,key)),np.ravel(expected[key]),rtol=1e-10,atol=1e-13)
        for key in ("G","k","alpha","speed","wavelength","lossTangent","viscosity"):
            np.testing.assert_allclose(getattr(s.properties,key),expected["properties"][key],rtol=1e-11)
        v=snapshot(s,float(ref["requested"]),float(ref["depth"]),str(ref["component"]))
        for key in ("ur","uz","topRadial","topAxial","sideHorizontal","sideAxial"):
            target=np.asarray(ref["v"][key]); actual=np.asarray(getattr(v,key))
            error=np.linalg.norm((actual-target).ravel())/max(np.linalg.norm(target.ravel()),1e-30)
            assert error<5*tolerance,(path.name,"snapshot",key,error)
        q=recording(s,137,"Camera samples",float(ref["requested"]))
        assert abs(q.time-ref["q"]["time"])<1e-12
        assert q.aliasRisk==bool(ref["q"]["aliasRisk"])
        assert s.interference["warning"]==bool(expected["interference"]["warning"])
        result[path.stem]=dict(tolerance=tolerance,errors=errors)
        print(path.stem,errors,flush=True)
    return result


if __name__=="__main__":
    parser=argparse.ArgumentParser(); parser.add_argument("--reference",type=Path)
    parser.add_argument("--output",type=Path,default=Path(__file__).parent/"validation"/"results.json")
    args=parser.parse_args()
    with threadpool_limits(limits=2):
        results=dict(mechanics=mechanics(),matlab=compare(args.reference) if args.reference else {})
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(results,indent=2),encoding="utf-8")
    print("PASS",args.output)
