import sys, bpy
sys.path.append(bpy.utils.system_resource('SCRIPTS', path="addons_core"))
from io_scene_fbx import parse_fbx
path = sys.argv[sys.argv.index("--") + 1]
root, ver = parse_fbx.parse(path)


def find(e, name):
    for c in e.elems:
        if c.id == name.encode():
            return c


for e in root.elems:
    if e.id == b'GlobalSettings':
        props = find(e, 'Properties70')
        for p in props.elems:
            k = p.props[0].decode()
            if k in ('UnitScaleFactor', 'OriginalUnitScaleFactor', 'UpAxis', 'UpAxisSign', 'FrontAxis',
                     'FrontAxisSign', 'CoordAxis', 'CoordAxisSign'):
                print('GS', k, p.props[-1])
    if e.id == b'Objects':
        for o in e.elems:
            if o.id == b'Geometry':
                v = find(o, 'Vertices').props[0]
                xs, ys, zs = v[0::3], v[1::3], v[2::3]
                print('geom', o.props[1], 'x', min(xs), max(xs), 'y', min(ys), max(ys), 'z', min(zs), max(zs))
            if o.id == b'Model':
                p = find(o, 'Properties70')
                for q in (p.elems if p else []):
                    if q.props[0] in (b'Lcl Scaling', b'Lcl Translation', b'Lcl Rotation'):
                        print(' model', o.props[1][:30], o.props[2], q.props[0].decode(), [round(x, 3) for x in q.props[-3:]])
