"""Sculpte la colline de l'essai et l'ecrit dans land/hill.json (hauteurs tous les 0,5 m, riviere a 0)."""
import json
from pathlib import Path
import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter
S=.5;X0,Z0,W,D=-32,-30,64,60
X,Z=np.meshgrid(np.arange(X0,X0+W+S/2,S),np.arange(Z0,Z0+D+S/2,S))
def smooth(l,n=14):
    p=[np.array(q,float) for q in l];p=[2*p[0]-p[1]]+p+[2*p[-1]-p[-2]];o=[]
    for i in range(1,len(p)-2):
        a,b,c,d=p[i-1:i+3]
        for t in np.arange(n)/n:o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.array(o+[p[-2]])
def near(l):
    d=np.stack([np.hypot(X-q[0],Z-q[1]) for q in l]);return d.min(0),d.argmin(0)
FLATS=[((0,6),5.2,3.0),((3,-8),6.2,7.0),((-19,-13),2.6,9.5),((-7,13.2),2.2,.8),((4,13.4),2.4,.8)]
pts=[[-32,12,1.2],[-22,13,1.2],[-14,13.5,.8],[10,13,.9],[12.2,8,.9],[12.3,0,.8],[12.4,-8,.8],[12.6,-16,.9],[10.4,4,3.2],[-8,8,2.2],[-8,2,4.2],[-7,-4,6.6],[-6,-10,7.6],[-6,-18,8.8],[2,-19,8.6],[9,-17,6.5],[8,-26,8],[-4,-27,9.6],[-19,-6,8.2],[-18,2,5.6],[-20,8,3],[-28,-16,10.2],[-20,-22,10],[-30,-28,11],[-29,-4,7.5],[-29,5,4],[26,-20,3.5],[26,0,2.6],[26,14,2.5],[12,27,2.4],[-10,27,2.6],[-30,27,3],[8,2,3.6],[7.5,0,4.4]]
for (x,z),r,h in FLATS:
    pts.append([x,z,h]);pts+= [[x+r*np.cos(a),z+r*np.sin(a),h] for a in np.arange(12)*np.pi/6]
pts=np.array(pts,float)
H=gaussian_filter(RBFInterpolator(pts[:,:2],pts[:,2],kernel="linear")(np.c_[X.ravel(),Z.ravel()]).reshape(X.shape),.9)
gul=smooth([(-11.5,-32,8),(-11.5,-20,5.6),(-11.5,-11,4.4),(-12.5,-2,3),(-14,6,1.3),(-14.5,13,.5)])
d,i=near(gul);w=np.clip(1-d/3.6,0,1);w=w*w*(3-2*w);H=H*(1-w)+np.minimum(H,gul[i,2])*w
for (x,z),r,h in FLATS:
    q=np.clip((r-np.hypot(X-x,Z-z))/.8,0,1);H=H*(1-q)+h*q
riv=smooth([(-40,17),(-24,18),(-8,17.2),(4,17.6),(12,14.5),(15.8,6),(15.8,-6),(16,-18),(19,-34)])
d,i=near(riv);q=np.clip((3.3-d)/1.1,0,1);H=H*(1-q)-.7*q
def at(x,z):return H[int(round((z-Z0)/S)),int(round((x-X0)/S))]
if __name__=="__main__":
    for n,l in {"falaise":[(x,-8) for x in range(7,18)],"T1-T2":[(1.5,z) for z in range(3,-6,-1)],"ravin":[(x,-12) for x in range(-20,0,2)],"chemin ouest":[(-7,z) for z in range(14,-10,-2)]}.items():print(n,[round(float(at(*p)),1) for p in l])
    out=Path(__file__).resolve().parent.parent/"land/hill.json"
    out.write_text(json.dumps({"origin":[X0,Z0],"step":S,"columns":H.shape[1],"rows":H.shape[0],"heights":[round(float(v),2) for v in H.ravel()],"river":[[round(float(a),2),round(float(b),2)] for a,b in riv]}))
