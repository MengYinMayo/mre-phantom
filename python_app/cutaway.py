"""Axisymmetric cutaway rendering; no change to the simulated domain."""
import numpy as np
from scipy.interpolate import RegularGridInterpolator
from matplotlib.colors import Normalize, ListedColormap, LinearSegmentedColormap
from matplotlib.cm import ScalarMappable
from matplotlib.ticker import FuncFormatter
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
from core import CONTAINER
from wave_palette import AWAVE


def palette(black):
    return ListedColormap(AWAVE, name="awave") if black else LinearSegmentedColormap.from_list(
        "blue_white_red", [(0.15,.3,.8),(1,1,1),(.8,.15,.15)], N=257)


def sample(s, field, r, z):
    r,z=np.broadcast_arrays(r,z)
    return RegularGridInterpolator((s.z,s.r),field)(np.stack((z,r),axis=-1))


def surfaces(s,v,axial):
    c=s.config; d=v.depth; container=c.sourceMode==CONTAINER
    first,last=(d,c.height) if container else (0,d)
    # Display sampling only; the full solver grid is retained for interpolation.
    r=np.linspace(0,c.radius,min(len(s.r),61))
    z=np.unique(np.r_[first,s.z[(s.z>first)&(s.z<last)],last])
    if len(z)==1: z=np.repeat(z,2)
    th=np.linspace(-np.pi/2,np.pi,81)
    field=v.uz if axial else v.ur
    R,T=np.meshgrid(r,th)
    result=[(1000*R*np.cos(T),1000*R*np.sin(T),np.full_like(R,-1000*d),sample(s,field,R,d)*1e6)]
    T,Z=np.meshgrid(th,z)
    result.append((1000*c.radius*np.cos(T),1000*c.radius*np.sin(T),-1000*Z,sample(s,field,c.radius,Z)*1e6))
    R,Z=np.meshgrid(r,z)
    for angle in (-np.pi/2,np.pi):
        result.append((1000*R*np.cos(angle),1000*R*np.sin(angle),-1000*Z,sample(s,field,R,Z)*1e6))
    if not container and d>0:
        R,T=np.meshgrid(r,th)
        result.append((1000*R*np.cos(T),1000*R*np.sin(T),np.zeros_like(R),sample(s,field,R,0)*1e6))
    return result


def vectors(s,v,scale):
    c=s.config; d=v.depth; container=c.sourceMode==CONTAINER
    first,last=(d,c.height) if container else (0,d)
    offset=min(c.radius,c.height)*1000*.002
    r=np.linspace(.08*c.radius,.92*c.radius,7)
    R,T=np.meshgrid(r,np.linspace(-np.pi/2+.1,np.pi-.1,9))
    ur=sample(s,v.ur,R,d)
    result=[(1000*R*np.cos(T),1000*R*np.sin(T),np.full_like(R,-1000*d+(1 if container else -1)*offset),
             scale*ur*np.cos(T),scale*ur*np.sin(T),np.zeros_like(R))]
    if first!=last:
        R,Z=np.meshgrid(r,np.linspace(first+.05*(last-first),last-.05*(last-first),9))
        ur=sample(s,v.ur,R,Z); uz=sample(s,v.uz,R,Z)
        for k,angle in enumerate((-np.pi/2,np.pi)):
            x=1000*R*np.cos(angle); y=1000*R*np.sin(angle)
            if k==0: x=x-offset
            else: y=y-offset
            result.append((x,y,-1000*Z,scale*ur*np.cos(angle),scale*ur*np.sin(angle),-scale*uz))
    return result


def draw(ax,s,v,axial,limit,azimuth,elevation,cmap,scale,black):
    c=s.config; fg="white" if black else "black"; bg="black" if black else "white"
    ax.set_facecolor(bg); norm=Normalize(-limit,limit)
    data=surfaces(s,v,axial); arrows=vectors(s,v,scale)
    # One collection depth-sorts all faces together; separate surface artists
    # can incorrectly obscure the cut plane in Matplotlib's painter renderer.
    polygons=[]; colors=[]
    for x,y,z,u in data:
        xyz=np.stack((x,y,z),axis=-1)
        polygons.append(np.stack((xyz[:-1,:-1],xyz[:-1,1:],xyz[1:,1:],xyz[1:,:-1]),axis=-2).reshape(-1,4,3))
        colors.append(cmap(norm((u[:-1,:-1]+u[:-1,1:]+u[1:,1:]+u[1:,:-1])/4)).reshape(-1,4))
    ax.computed_zorder=False
    ax.add_collection3d(Poly3DCollection(np.concatenate(polygons),facecolors=np.concatenate(colors),
                                       edgecolors="none",antialiased=False,zorder=1))
    first,last=(v.depth,c.height) if c.sourceMode==CONTAINER else (0,v.depth)
    th=np.linspace(-np.pi/2,np.pi,121)
    def line(x,y,z,style="-"):
        ax.plot(np.asarray(x)*1000,np.asarray(y)*1000,-np.asarray(z)*1000,color=fg,lw=.7,ls=style,zorder=3)
    for zz in (first,last):
        line(c.radius*np.cos(th),c.radius*np.sin(th),np.full_like(th,zz))
        for a in (-np.pi/2,np.pi): line([0,c.radius*np.cos(a)],[0,c.radius*np.sin(a)],[zz,zz])
    for a in (0,np.pi/2,np.pi,3*np.pi/2):
        line(np.full(2,c.radius*np.cos(a)),np.full(2,c.radius*np.sin(a)),[first,last])
    line([0,0],[0,0],[first,last])
    hidden=0 if c.sourceMode==CONTAINER else c.height
    if hidden!=v.depth:
        th=np.linspace(0,2*np.pi,121)
        line(c.radius*np.cos(th),c.radius*np.sin(th),np.full_like(th,hidden),":")
        for a in (0,np.pi/2,np.pi,3*np.pi/2):
            line(np.full(2,c.radius*np.cos(a)),np.full(2,c.radius*np.sin(a)),[hidden,v.depth],":")
    if scale>0:
        for arrow in arrows: ax.quiver(*arrow,color=fg,linewidth=.7,arrow_length_ratio=.25,normalize=False,zorder=4)
    ax.set(xlim=(-c.radius*1000,c.radius*1000),ylim=(-c.radius*1000,c.radius*1000),zlim=(-c.height*1000,0),
           xlabel="x (mm)",ylabel="y (mm)",zlabel="Depth (mm)")
    # MATLAB azimuth zero looks along -y; Matplotlib zero looks along +x.
    ax.set_box_aspect((2*c.radius,2*c.radius,c.height)); ax.view_init(elev=elevation,azim=azimuth-90)
    ax.zaxis.set_major_formatter(FuncFormatter(lambda z,pos:f"{abs(z):g}")); ax.grid(False)
    ax.tick_params(colors=fg,labelsize=7)
    for axis in (ax.xaxis,ax.yaxis,ax.zaxis):
        axis.label.set_color(fg); axis.line.set_color(fg); axis.set_pane_color((0,0,0,0))
    colorbar=ax.figure.colorbar(ScalarMappable(norm=norm,cmap=cmap),ax=ax,shrink=.65,pad=.03)
    colorbar.set_label("Displacement (µm)",color=fg,fontsize=8); colorbar.ax.tick_params(colors=fg,labelsize=7)
    colorbar.outline.set_edgecolor(fg)
    ax._mre_surfaces=data; ax._mre_vectors=arrows; ax._mre_limit=limit; ax._mre_scale=scale
