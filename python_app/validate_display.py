"""Analytic display checks independent of the numerical wave solver."""
from types import SimpleNamespace as NS
import numpy as np
from core import Config, CONTAINER, TOP
from cutaway import surfaces, vectors, palette


def run():
    c=Config(); r=np.linspace(0,c.radius,31); z=np.linspace(0,c.height,41)
    R,Z=np.meshgrid(r,z); s=NS(config=c,r=r,z=z)
    v=NS(depth=.073,ur=2*R,uz=3*Z); scale=7
    for mode in (CONTAINER,TOP):
        c.sourceMode=mode
        data=surfaces(s,v,True)
        np.testing.assert_allclose(data[0][3],3*v.depth*1e6)
        for x,y,zz,color in data[1:4]: np.testing.assert_allclose(color,-3*zz*1000,atol=1e-9)
        first,last=(v.depth,c.height) if mode==CONTAINER else (0,v.depth)
        assert np.max(data[2][2])==-1000*first and np.min(data[2][2])==-1000*last
        arrows=vectors(s,v,scale)
        x,y,zz,u,w,t=arrows[0]
        np.testing.assert_allclose(u,2*x/1000*scale,atol=1e-14)
        np.testing.assert_allclose(w,2*y/1000*scale,atol=1e-14)
        np.testing.assert_array_equal(t,0)
        for x,y,zz,u,w,t in arrows[1:]: np.testing.assert_allclose(t,3*zz/1000*scale)
    np.testing.assert_array_equal(palette(True)(np.array([127,128]))[:,:3],0)
    np.testing.assert_array_equal(palette(False)(128)[:3],1)
    return True
