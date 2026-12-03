function mesh=container_mesh(c)
% Axisymmetric bilinear quadrilateral elements; 2*pi*r volume weighting.
% Deviatoric strain and consistent mass use 2x2 Gauss integration.
% Element-averaged volumetric strain (B-bar) avoids near-incompressible locking.
assert(c.nr>=3 && c.nz>=3 && c.radius>0 && c.height>0);
assert(c.nr*c.nz<=40000,'Container mesh exceeds 40000 nodes; reduce geometry/frequency or increase modulus.');
r=linspace(0,c.radius,c.nr); z=linspace(0,c.height,c.nz)';
n=c.nr*c.nz; ne=(c.nr-1)*(c.nz-1);
ii=zeros(64,ne); jj=ii; dd=ii; vv=ii; mm=ii;
dr=r(2)-r(1); dz=z(2)-z(1); gp=[-1 1]/sqrt(3);
Cdev=diag([2 2 2 1]); Cdev(1:3,1:3)=Cdev(1:3,1:3)-2/3;
e=0;
for ir=1:c.nr-1
    % All axial elements in this radial column share the same matrices.
    kd=zeros(8); mass=kd; bvol=zeros(1,8); volume=0;
    for xi=gp
        for eta=gp
            N=[(1-xi)*(1-eta) (1+xi)*(1-eta) (1+xi)*(1+eta) (1-xi)*(1+eta)]/4;
            Nr=[-(1-eta) (1-eta) (1+eta) -(1+eta)]/(2*dr);
            Nz=[-(1-xi) -(1+xi) (1+xi) (1-xi)]/(2*dz);
            rq=r(ir)+(xi+1)*dr/2;
            B=zeros(4,8); B(1,1:2:8)=Nr; B(2,2:2:8)=Nz;
            B(3,1:2:8)=N/rq; B(4,1:2:8)=Nz; B(4,2:2:8)=Nr;
            Nv=zeros(2,8); Nv(1,1:2:8)=N; Nv(2,2:2:8)=N;
            weight=2*pi*rq*dr*dz/4;
            kd=kd+B'*Cdev*B*weight;
            mass=mass+Nv'*Nv*weight;
            bvol=bvol+sum(B(1:3,:),1)*weight; volume=volume+weight;
        end
    end
    kv=(bvol'*bvol)/volume;
    for iz=1:c.nz-1
        e=e+1;
        nodes=[iz+(ir-1)*c.nz iz+ir*c.nz iz+1+ir*c.nz iz+1+(ir-1)*c.nz];
        dofs=reshape([2*nodes-1;2*nodes],1,8);
        [I,J]=ndgrid(dofs,dofs);
        ii(:,e)=I(:); jj(:,e)=J(:); dd(:,e)=kd(:); vv(:,e)=kv(:); mm(:,e)=mass(:);
    end
end
mesh.Kd=sparse(ii(:),jj(:),dd(:),2*n,2*n);
mesh.Kv=sparse(ii(:),jj(:),vv(:),2*n,2*n);
mesh.M=sparse(ii(:),jj(:),mm(:),2*n,2*n);
mesh.r=r; mesh.z=z;
wall=(c.nr-1)*c.nz+(1:c.nz); bottom=c.nz:c.nz:n;
bonded=unique([wall bottom]);
if strcmp(c.containerTop,'Bonded lid'), bonded=unique([bonded 1:c.nz:n]); end
mesh.bonded=bonded;
mesh.fixed=unique([2*bonded-1 2*bonded 2*(1:c.nz)-1]);
mesh.free=setdiff(1:2*n,mesh.fixed);
mesh.translation=zeros(2*n,1); mesh.translation(2:2:end)=1;
mesh.solver='Axisymmetric Q1 B-bar, consistent mass, 2x2 Gauss';
end
