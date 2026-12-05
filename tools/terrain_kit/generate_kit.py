"""World 1 mesh kit v0.1. Python 3 + numpy + trimesh. Z-up authoring, Y-up GLB.
Run: python generate_kit.py [output-directory]. No Roblox upload or gameplay changes.
"""
import sys, json
from pathlib import Path
import numpy as np
import trimesh

OUT = Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).parent
BASE=-2.0
GRASS=np.array([133,194,69]); ROCK=np.array([151,98,64])

def solid(rings, side_colors, bottom, top, name):
    n=len(rings[0]); v=np.vstack(rings); f=[]; c=[]
    for k in range(len(rings)-1):
        for i in range(n):
            j=(i+1)%n; a=k*n+i; b=k*n+j; d=(k+1)*n+i; e=(k+1)*n+j
            f.extend([(a,b,e),(a,e,d)]); col=side_colors[k][i]; c.extend([col,col])
    for k,col in [(0,bottom),(len(rings)-1,top)]:
        center=len(v); v=np.vstack([v,rings[k].mean(axis=0)])
        for i in range(n):
            a=k*n+i; b=k*n+(i+1)%n
            f.append((center,b,a) if k==0 else (center,a,b)); c.append(col)
    m=trimesh.Trimesh(vertices=v,faces=f,process=False); m.fix_normals()
    m.visual.face_colors=np.c_[np.clip(c,0,255).astype(np.uint8),np.full(len(c),255,dtype=np.uint8)]
    m.metadata['name']=name
    assert np.all(m.area_faces>1e-10), name
    assert m.is_watertight and m.volume>0, name
    return m

def tile(name,w,d,low,high,exposed,seed):
    """Local top elevation rises along +Y. S/E/N/W edges not exposed are exact join planes.
    Standard seam endpoints at x=±w/2, y=±d/2, z=low or high.
    """
    rng=np.random.default_rng(seed)
    corners=np.array([[-w/2,-d/2],[w/2,-d/2],[w/2,d/2],[-w/2,d/2]])
    sides='SENW'; normals=np.array([[0,-1],[1,0],[0,1],[-1,0]])
    p=[]; inset=[]; phase=[]; panel=[]; exposed_segment=[]
    for k in range(4):
        a,b=corners[k],corners[(k+1)%4]; count=max(2,round(np.linalg.norm(b-a)/4))
        for i in range(count):
            # Three points per rock panel: narrow groove and broad rock face.
            for t in (0,.18,.82):
                q=a+(b-a)*(i+t)/count; p.append(q)
                direction=np.zeros(2)
                for side,normal in zip(sides,normals):
                    if side not in exposed: continue
                    if (side=='S' and abs(q[1]+d/2)<1e-8 or side=='N' and abs(q[1]-d/2)<1e-8 or side=='E' and abs(q[0]-w/2)<1e-8 or side=='W' and abs(q[0]+w/2)<1e-8): direction+=normal
                # A corner on any join edge stays exact (including top endpoint).
                on_edge = [abs(q[1]+d/2)<1e-8,abs(q[0]-w/2)<1e-8,abs(q[1]-d/2)<1e-8,abs(q[0]+w/2)<1e-8]
                if any(on and side not in exposed for on,side in zip(on_edge,sides)): direction[:]=0
                elif np.count_nonzero(direction)==2: direction*=.35
                inset.append(direction); phase.append(rng.uniform(-1,1)); panel.append(t==0); exposed_segment.append(sides[k] in exposed)
    p=np.array(p); inset=np.array(inset); phase=np.array(phase); panel=np.array(panel); ext=np.array(exposed_segment); n=len(p)
    def height(q): return low+(high-low)*(q[:,1]+d/2)/d
    def ring(amount,z):
        q=p-inset*np.maximum(0,np.broadcast_to(amount,(n,)))[:,None]; return np.c_[q,z(q) if callable(z) else np.broadcast_to(z,(n,))]
    # Sculpt only exposed outlines; preserve every non-exposed join edge.
    # A scalloped grass perimeter is separate from deeper vertical rock relief.
    corner_mask=(np.abs(p[:,0])==w/2)&(np.abs(p[:,1])==d/2)
    scallop=np.where(corner_mask,.75,.38+.27*phase+np.where(panel,.24,0))
    p=p-inset*scallop[:,None]
    top=height(p); cap=.68; delta=np.where(panel,.67,0)+.20*phase
    # Depth relief only on exposed edges, with inward-only offsets to avoid crossing tile footprint.
    def rock_level(frac): return lambda q: BASE+frac*(height(q)-cap-BASE)
    rr=[ring(.48,BASE),ring(.10+delta*.8,rock_level(.17)),ring(.18+delta,rock_level(.54)),ring(.32+delta*.6,rock_level(.83)),ring(.38,lambda q:height(q)-cap)]
    rc=ROCK*np.where(panel,.88,1.0)[:,None]*rng.uniform(.91,1.10,(n,1))
    body=solid(rr,[rc*.83,rc,rc*1.04,rc*.99],ROCK*.8,ROCK,name+'_Rock')
    # Grass top remains planar; side bevels recede only on exposed edges.
    gr=[ring(.38,lambda q:height(q)-cap),ring(.08,lambda q:height(q)-.36),ring(0,lambda q:height(q)-.18),ring(.22, height)]
    gc=GRASS*rng.uniform(.91,1.04,(n,1))
    grass=solid(gr,[gc*.69,gc*.87,gc*1.02],GRASS*.70,GRASS,name+'_Grass')
    return [body,grass]

def rock(name,seed,scale):
    rng=np.random.default_rng(seed); a=np.arange(7)*2*np.pi/7
    ring=np.c_[np.cos(a),np.sin(a)]*rng.uniform(.83,1.13,(7,1)); h=scale[2]
    def r(s,z,offset=0): return np.c_[ring*np.array(scale[:2])*s+offset,np.broadcast_to(z,(7,))]
    palette=np.array([134,145,154])*rng.uniform(.88,1.13,(7,1))
    return [solid([r(.72,0),r(1,.23*h),r(.89,.72*h,.12),r(.55,h,.18)], [palette*.85,palette,palette*1.08],palette.mean(0)*.8,palette.mean(0)*1.08,name)]

def outcrop(seed=92):
    """Freestanding sculpted landform; NOT a snap tile."""
    rng=np.random.default_rng(seed); a=np.arange(20)*2*np.pi/20
    q=np.c_[np.sign(np.cos(a))*np.abs(np.cos(a))**.70*10,
            np.sign(np.sin(a))*np.abs(np.sin(a))**.70*7.5]
    q*=rng.uniform(.91,1.08,(20,1)); n=len(q)
    p=[]; depth=[]; shade=[]
    for i in range(n):
        for t,k in [(0,.89),(.16,1.02),(.83,1.02)]:
            p.append(q[i]*(1-t)+q[(i+1)%n]*t); depth.append(k); shade.append(.88 if t==0 else rng.uniform(.95,1.08))
    p=np.array(p); depth=np.array(depth); shade=np.array(shade); n=len(p)
    fringe=4.9+rng.uniform(-.16,.10,n)
    def r(s,z): return np.c_[p*np.broadcast_to(s,(n,))[:,None],np.broadcast_to(z,(n,))]
    rc=ROCK*shade[:,None]; gc=GRASS*rng.uniform(.91,1.07,(n,1))
    return [solid([r(.88,0),r(depth*.96,.4),r(depth,2.1),r(depth*.94,4.1),r(.95,fringe)], [rc*.8,rc,rc*1.03,rc*.99],ROCK*.8,ROCK,'Outcrop_Rock'),
            solid([r(.95,fringe),r(1.02,5.17),r(1.02,5.43),r(.99,5.6)], [gc*.70,gc*.87,gc*1.05],GRASS*.7,GRASS,'Outcrop_Grass')]

def grass_tuft(seed=93):
    rng=np.random.default_rng(seed); meshes=[]
    for i in range(5):
        angle=i*2.4; direction=np.array([np.cos(angle),np.sin(angle)]); cross=np.array([-direction[1],direction[0]])
        base=direction*rng.uniform(.10,.42); h=rng.uniform(.75,1.55); width=rng.uniform(.20,.34)
        def rr(center,z,s):
            return np.array([np.r_[center+u*direction*width*s+v*cross*width*s,z] for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]])
        c=np.array([91,157,47])*rng.uniform(.89,1.16)
        meshes.append(solid([rr(base,0,.65),rr(base+direction*.18,h*.55,1),rr(base+direction*.47,h,.14)],[np.tile(c,(4,1)),np.tile(c*1.14,(4,1))],c*.8,c*1.1,f'Tuft_{i}'))
    return meshes

def export(path,meshes):
    scene=trimesh.Scene()
    for i,m in enumerate(meshes):
        copy=m.copy(); colors=m.visual.face_colors.copy(); copy.unmerge_vertices()
        srgb=colors[:,:3]/255.; linear=np.where(srgb<=.04045,srgb/12.92,((srgb+.055)/1.055)**2.4)
        copy.visual.vertex_colors=np.repeat(np.c_[np.rint(linear*255).astype(np.uint8),colors[:,3]],3,axis=0)
        copy.apply_transform(trimesh.transformations.rotation_matrix(-np.pi/2,[1,0,0]))
        name=f'{m.metadata["name"]}_{i:03d}'; scene.add_geometry(copy,geom_name=name,node_name=name)
    path.write_bytes(scene.export(file_type='glb'))
    loaded=trimesh.load(path,force='scene'); assert len(loaded.geometry)==len(meshes)
    assert sum(len(m.faces) for m in loaded.geometry.values())==sum(len(m.faces) for m in meshes)

def moved(meshes,x,y,z=0):
    result=[]
    for m in meshes:
        c=m.copy(); c.apply_translation([x,y,z]); result.append(c)
    return result

def build():
    specs={
       'meadow':(24,24,0,0,'',12),
       'low_ledge':(24,12,3,3,'SENW',21),
       'cliff_straight':(24,24,6,6,'S',34),
       'cliff_corner':(24,24,6,6,'SW',45),
       'cliff_island':(24,24,6,6,'SENW',56),
       'ramp':(24,24,0,6,'EW',67),
    }
    assets={n:tile(n,*s) for n,s in specs.items()}
    assets['rock_cluster']=rock('Rock_A',81,(2.8,2.2,3.1))+moved(rock('Rock_B',82,(1.7,1.5,1.8)),3,-1)+moved(rock('Rock_C',83,(1.1,.9,1.3)),-2.6,-1.4)
    assets['sculpted_outcrop']=outcrop()
    assets['grass_tuft']=grass_tuft()
    # Layout: two rows of low meadow, a ramp, and two joined elevated tiles.
    # Explicit edge masks for outer perimeter and internal height transitions.
    # A recessed continuous floor under the modular tiles closes exposed cliff-to-meadow gaps.
    assembly=moved(tile('Underlay',48,72,-.045,-.045,'',100),12,0)
    for name,x,y,s in [
      ('Meadow_SW',0,-24,(24,24,0,0,'SW',101)),
      ('Meadow_SE',24,-24,(24,24,0,0,'SE',102)),
      ('Ramp_W',0,0,(24,24,0,6,'WE',103)),
      ('Meadow_E',24,0,(24,24,0,0,'E',104)),
      ('Upper_NW',0,24,(24,24,6,6,'WN',105)),
      ('Upper_NE',24,24,(24,24,6,6,'SEN',106)),
    ]: assembly+=moved(tile(name,*s),x,y)
    assembly+=moved(assets['rock_cluster'],30,-28,0)+moved(assets['rock_cluster'],-6,28,6)
    for x,y,z in [(28,-23,0),(34,-25,0),(3,-15,0),(-8,25,6),(-3,30,6),(26,18,6),(31,20,6)]: assembly+=moved(assets['grass_tuft'],x,y,z)
    return assets,assembly

if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True); assets,assembly=build(); stats={}
    for n,meshes in {**assets,'assembly_demo':assembly}.items():
        export(OUT/(n+'.glb'),meshes); stats[n]={'triangles':sum(len(m.faces) for m in meshes),'meshes':len(meshes)}
    (OUT/'manifest.json').write_text(json.dumps(stats,indent=2)+'\n'); print(json.dumps(stats,indent=2))
