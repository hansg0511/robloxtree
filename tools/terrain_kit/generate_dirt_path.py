"""Continuous textured trail meshes. Python: numpy scipy pillow trimesh.
Authoring coordinates Z-up; exported GLB is Y-up. Units: studs.
"""
import argparse
from pathlib import Path
import numpy as np
from scipy.spatial import Delaunay
from PIL import Image, ImageDraw
import trimesh


def generate(out, length=117., width=18., amplitude=6.5, seed=504, color=(187,119,76), facet_size=5.2, thickness=.12):
    if min(length,width,facet_size,thickness)<=0 or abs(amplitude)>length/8:
        raise ValueError('Invalid dimensions or excessive bend')
    out=Path(out); out.mkdir(parents=True,exist_ok=True)
    n=max(12,int(np.ceil(length/.75)))
    t=np.linspace(0,1,n+1)
    x=amplitude*np.sin(2*np.pi*t)*np.sin(np.pi*t)
    dx=amplitude*(2*np.pi*np.cos(2*np.pi*t)*np.sin(np.pi*t)+np.pi*np.sin(2*np.pi*t)*np.cos(np.pi*t))/length
    center=np.c_[x,length*t]
    normal=np.c_[np.ones_like(t),-dx];normal/=np.linalg.norm(normal,axis=1)[:,None]
    left=center-normal*width/2; right=center+normal*width/2
    xy=np.stack([left,right],axis=1).reshape(-1,2)
    # A single welded watertight ribbon with flat top and bottom.
    v=np.vstack([np.c_[xy,np.zeros(len(xy))],np.c_[xy,np.full(len(xy),-thickness)]])
    m=len(xy); f=[]
    for i in range(n):
        a,b,c,d=2*i,2*i+1,2*i+2,2*i+3
        f.extend([(a,b,c),(b,d,c),(a+m,c+m,b+m),(b+m,c+m,d+m)])
    perimeter=list(range(0,m,2))+list(range(m-1,0,-2))
    for a,b in zip(perimeter,perimeter[1:]+perimeter[:1]):
        f.extend([(a,b,b+m),(a,b+m,a+m)])
    mesh=trimesh.Trimesh(vertices=v,faces=f,process=False);mesh.fix_normals()
    assert mesh.is_watertight and mesh.is_winding_consistent and mesh.volume>0 and len(mesh.split())==1
    lo=xy.min(0)-.5;hi=xy.max(0)+.5;extent=hi-lo
    # Bake large irregular triangular dirt colours onto a single flat image.
    rng=np.random.default_rng(seed); pts=[]
    for yy in np.arange(-facet_size,extent[1]+2*facet_size,facet_size):
        for xx in np.arange(-facet_size,extent[0]+2*facet_size,facet_size):
            pts.append([xx+rng.uniform(-.34,.34)*facet_size,yy+rng.uniform(-.34,.34)*facet_size])
    pts=np.array(pts);tri=Delaunay(pts).simplices
    resolution=np.maximum(64,np.ceil(extent*20).astype(int)); resolution=np.minimum(resolution,4096)
    im=Image.new('RGB',tuple(resolution),tuple(color)); draw=ImageDraw.Draw(im)
    def pixel(p):
        return tuple((p/extent*np.array([resolution[0]-1,-resolution[1]+1])+[0,resolution[1]-1]).tolist())
    palette=np.array(color,float)
    for ids in tri:
        tone=rng.choice([-0.075,-0.04,-0.017,0.0,.025,.052,.085],p=[.08,.17,.18,.17,.18,.15,.07])
        rgb=tuple(np.clip(np.rint(palette*(1+tone)+np.array([0,4,6])*tone),0,255).astype(int))
        draw.polygon([pixel(p) for p in pts[ids]],fill=rgb)
    uv=(v[:,:2]-lo)/extent
    mesh.visual=trimesh.visual.texture.TextureVisuals(uv=uv,material=trimesh.visual.material.PBRMaterial(name='CartoonDirt',baseColorTexture=im,metallicFactor=0,roughnessFactor=1))
    mesh.apply_transform(trimesh.transformations.rotation_matrix(-np.pi/2,[1,0,0]));mesh.metadata['name']='ContinuousDirtTrail'
    target=out/'dirt_path.glb';target.write_bytes(mesh.export(file_type='glb'));im.save(out/'dirt_texture.png')
    loaded=trimesh.load(target,force='scene');assert len(loaded.geometry)==1
    g=next(iter(loaded.geometry.values()));assert len(g.faces)==len(mesh.faces) and g.visual.uv is not None and g.visual.material.baseColorTexture is not None
    # Actual top-view surface, clipped to the exported mesh footprint.
    mask=Image.new('L',im.size); ImageDraw.Draw(mask).polygon([pixel(xy[i]-lo) for i in perimeter],fill=255)
    return mesh,im,mask,extent

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--out',default='dirt_path');p.add_argument('--length',type=float,default=117);p.add_argument('--width',type=float,default=18);p.add_argument('--amplitude',type=float,default=6.5);p.add_argument('--seed',type=int,default=504);p.add_argument('--color',type=int,nargs=3,default=[187,119,76]);p.add_argument('--facet-size',type=float,default=5.2);p.add_argument('--thickness',type=float,default=.12);a=p.parse_args();mesh,*_=generate(**vars(a));print(len(mesh.vertices),'vertices;',len(mesh.faces),'triangles; one closed mesh')
