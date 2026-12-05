"""Sapwood rock kit 04: deterministic flat-shaded stone meshes, Z-up authoring.
Dependencies: numpy, scipy, trimesh. GLB files exported Y-up, ground at Y=0.
"""
from pathlib import Path
import sys, json
import numpy as np
from scipy.spatial import ConvexHull
import trimesh

OUT=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).parent
# width, depth, height (studs), ring count, random seed, superellipse exponent
SPECS={
 'ground_rock_a': (3.8,2.65,.48,8,401,.79),
 'ground_rock_b': (2.9,2.15,.38,7,407,.86),
 'sculpted_flat_a': (4.9,3.6,1.02,9,413,.78),
 'sculpted_flat_b': (3.8,2.9,.86,8,421,.84),
 'medium_rock_a': (3.7,3.0,2.0,8,431,.80),
 'medium_rock_b': (3.1,2.6,1.55,7,439,.89),
 'tall_rock_a': (3.0,2.75,3.15,7,449,.92),
 'tall_rock_b': (3.2,2.5,2.7,8,457,.87),
 'path_pebble_a': (.47,.36,.11,6,463,.90),
 'path_pebble_b': (.34,.27,.085,7,467,.83),
 'path_pebble_c': (.24,.20,.065,6,479,.95),
}
BASE=np.array([139,143,153],float)

def rock(name):
    w,d,h,n,seed,expo=SPECS[name]; rng=np.random.default_rng(seed)
    if name.startswith('path_pebble_'):
        # Asymmetric broken-stone silhouettes, not miniature round rocks.
        outlines = {
            'path_pebble_a': [(-.50,-.28),(.14,-.48),(.49,-.10),(.32,.42),(-.41,.27)],
            'path_pebble_b': [(-.50,-.24),(.38,-.40),(.48,.24),(-.13,.48),(-.45,.08)],
            'path_pebble_c': [(-.48,-.39),(.47,-.17),(.06,.50),(-.36,.28)],
        }
        q=np.array(outlines[name])*[w,d]
        low=np.c_[q*.82,np.zeros(len(q))]
        shoulder=np.c_[q,h*rng.uniform(.20,.44,len(q))]
        crown=np.array([[w*.16,-d*.08,h],[-w*.18,d*.11,h*.63]])
        v=np.vstack([low,shoulder,crown]); hull=ConvexHull(v)
        m=trimesh.Trimesh(vertices=v,faces=hull.simplices,process=True); m.fix_normals()
        assert m.is_watertight and m.volume>0 and np.min(m.area_faces)>1e-10, name
        shades=rng.uniform(.91,1.07,len(m.faces)); colors=np.clip(BASE[None,:]*shades[:,None],0,255).astype(np.uint8)
        m.visual.face_colors=np.c_[colors,np.full(len(colors),255,np.uint8)]
        m.metadata['name']=name
        return m
    a=np.arange(n)*2*np.pi/n+rng.uniform(-.12,.12,n)
    q=np.c_[np.sign(np.cos(a))*np.abs(np.cos(a))**expo,np.sign(np.sin(a))*np.abs(np.sin(a))**expo]
    q*=rng.uniform(.88,1.12,(n,1)); q-=q.mean(0)
    q*=np.array([w,d])/np.ptp(q,axis=0)
    # A genuinely planar sole, broad lower shoulders, then a tilted, sculpted crown.
    # Unequal upper heights, rotation and drift create facets without a tiered-cylinder look.
    low=np.c_[q*.77,np.zeros(n)]
    mid=np.c_[q,np.full(n,h*.22)+rng.uniform(-.045,.045,n)*h]
    upper=np.c_[q*rng.uniform(.75,.89,(n,1))+np.array([w*.025,-d*.04]),h*rng.uniform(.67,.84,n)]
    crown_angles=a[::2]+.17
    crown=np.c_[np.cos(crown_angles)*w*.24+ w*.06,np.sin(crown_angles)*d*.24-d*.04,h*rng.uniform(.91,1.0,len(crown_angles))]
    crest=np.array([[w*.035,d*.02,h]])
    v=np.vstack([low,mid,upper,crown,crest]); hull=ConvexHull(v)
    m=trimesh.Trimesh(vertices=v,faces=hull.simplices,process=True); m.fix_normals()
    assert m.is_watertight and m.volume>0 and np.min(m.area_faces)>1e-10, name
    # Single calm stone colour, small deterministic facet variations (not a gradient).
    shades=rng.uniform(.955,1.045,len(m.faces)); shades[m.face_normals[:,2]<-.9]=.86
    colors=np.clip(BASE[None,:]*shades[:,None],0,255).astype(np.uint8)
    m.visual.face_colors=np.c_[colors,np.full(len(colors),255,np.uint8)]
    m.metadata['name']=name
    return m

def placed(m,x,y,angle=0,scale=1):
    m=m.copy();m.apply_scale(scale);m.apply_transform(trimesh.transformations.rotation_matrix(angle,[0,0,1]));m.apply_translation([x,y,0]);return m

def export(name,meshes):
    scene=trimesh.Scene()
    for i,m in enumerate(meshes):
        c=m.copy(); colors=c.visual.face_colors.copy();c.unmerge_vertices()
        s=colors[:,:3]/255; linear=np.where(s<=.04045,s/12.92,((s+.055)/1.055)**2.4)
        c.visual.vertex_colors=np.repeat(np.c_[np.rint(linear*255).astype(np.uint8),colors[:,3]],3,axis=0)
        c.apply_transform(trimesh.transformations.rotation_matrix(-np.pi/2,[1,0,0]))
        nm=m.metadata.get('name',name)+'_'+str(i);scene.add_geometry(c,geom_name=nm,node_name=nm)
    path=OUT/(name+'.glb');path.write_bytes(scene.export(file_type='glb'))
    loaded=trimesh.load(path,force='scene'); assert sum(len(g.faces) for g in loaded.geometry.values())==sum(len(m.faces) for m in meshes)
    return path

def build():
    singles={n:[rock(n)] for n in SPECS}
    return {**singles,
      'mixed_rock_cluster':[rock('medium_rock_a'),placed(rock('sculpted_flat_b'),2.25,-.6,.4,.72),placed(rock('ground_rock_b'),-1.8,-.9,-.5,.75)],
      'flat_rock_cluster':[rock('sculpted_flat_a'),placed(rock('ground_rock_b'),2.35,-.8,.4,.75),placed(rock('ground_rock_a'),-2.1,.9,-.4,.47)],
      'path_pebble_cluster':[rock('path_pebble_a'),placed(rock('path_pebble_b'),.47,-.13,1.8,.88),placed(rock('path_pebble_c'),-.31,.41,-.7,.73),placed(rock('path_pebble_b'),.16,.78,2.5,.52)]}

if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True); assets=build(); manifest={}
    for n,ms in assets.items():
        export(n,ms); manifest[n]={'triangles':sum(len(m.faces) for m in ms),'mesh_count':len(ms),'watertight':all(m.is_watertight for m in ms)}
    (OUT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print(json.dumps(manifest,indent=2))
