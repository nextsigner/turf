import numpy as np, struct, json, sys
src, outdir, cell = sys.argv[1], sys.argv[2], float(sys.argv[3])
d=open(src,'rb').read(); n=int.from_bytes(d[80:84],'little')
dt=np.dtype([('n','<f4',3),('v','<f4',(3,3)),('a','<u2')])
V=np.frombuffer(d,dtype=dt,count=n,offset=84)['v'].astype(np.float64)  # n,3,3 (x,y,z) z up, cabeza hacia -y
XC=-1.5
# a coords Qt: X=x-XC, Y=z, Z=-y  (cabeza hacia +Z)
Q=np.empty_like(V); Q[...,0]=V[...,0]-XC; Q[...,1]=V[...,2]; Q[...,2]=-V[...,1]
# limites para la textura (vista de costado, cabeza a la derecha)
ZMIN,ZMAX=Q[...,2].min(),Q[...,2].max(); YMIN,YMAX=Q[...,1].min(),Q[...,1].max()
def uv(PQ):
    u=(PQ[:,2]-ZMIN)/(ZMAX-ZMIN); t=1-(PQ[:,1]-YMIN)/(YMAX-YMIN)
    # lado derecho (x>0, visto desde +X la foto queda espejada): espejar la zona del numero para que se lea derecho
    return np.stack([u,1-t],1)   # v=0 abajo (convencion OpenGL)
c=V.mean(1); x,y,z=c[:,0]-XC,c[:,1],c[:,2]
part=np.full(n,'cuerpo',dtype=object)
front=(z<30)&(y<5)&(y>-25); rear=(z<30)&(y>15)&((y<41.5)|(z<6))
part[front&(x<0)]='delIzq'; part[front&(x>=0)]='delDer'
part[rear&(x<0)]='traIzq'; part[rear&(x>=0)]='traDer'
part[(y<-25)&(z>44)]='cabeza'
# pivotes en coords Qt (X, Y, Z)
piv={'cuerpo':(0,0,0),'delIzq':(0,31,10),'delDer':(0,31,10),'traIzq':(0,31,-33),'traDer':(0,31,-33),'cabeza':(0,52,22)}
info={}
def pad(b): b.extend(b'\0'*(4-len(b)%4))
for p in piv:
    T=Q[part==p]-np.array(piv[p])
    P=T.reshape(-1,3)
    k=np.floor(P/cell).astype(np.int64)
    _,inv=np.unique(k,axis=0,return_inverse=True); inv=inv.ravel()
    m=inv.max()+1
    pos=np.zeros((m,3)); np.add.at(pos,inv,P); cnt=np.bincount(inv,minlength=m); pos/=cnt[:,None]
    F=inv.reshape(-1,3)
    F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
    F=np.unique(F,axis=0)
    used=np.unique(F); remap=np.full(m,-1); remap[used]=np.arange(len(used)); pos=pos[used]; F=remap[F]
    a,b,cc=pos[F[:,0]],pos[F[:,1]],pos[F[:,2]]; fn=np.cross(b-a,cc-a)
    nor=np.zeros_like(pos)
    for i in range(3): np.add.at(nor,F[:,i],fn)
    nor/=np.maximum(np.linalg.norm(nor,axis=1,keepdims=True),1e-12)
    assert len(pos)<65535, (p,len(pos))
    UV=uv(pos+np.array(piv[p]))
    # lado derecho (x>0, visto desde +X la foto queda espejada): espejar la zona del numero (por triangulo, copiando sus vertices)
    cu=UV[F].mean(1); cx=(pos[F][:,:,0]+piv[p][0]).mean(1)
    sel=(cx>0)&(cu[:,0]>0.36)&(cu[:,0]<0.46)&(1-cu[:,1]>0.31)&(1-cu[:,1]<0.51)
    if sel.any():
        vs=np.unique(F[sel]); nuevo=np.full(len(pos),-1); nuevo[vs]=len(pos)+np.arange(len(vs))
        uvm=UV[vs].copy(); uvm[:,0]=0.82-uvm[:,0]
        pos=np.vstack([pos,pos[vs]]); nor=np.vstack([nor,nor[vs]]); UV=np.vstack([UV,uvm])
        F=F.copy(); F[sel]=nuevo[F[sel]]
    assert len(pos)<65535
    vb=np.hstack([pos,nor,UV]).astype('<f4').tobytes(); ib=F.astype('<u2').tobytes()
    mn,mx=pos.min(0),pos.max(0)
    # ---- mesh v5 ----
    b=bytearray(); b+=struct.pack('<IHHI',3365961549,5,0,0)  # header; size later
    b+=struct.pack('<14I',0,3,32,0,len(vb), 3,0,len(ib), 0,1, 0,0, 7,2)
    b+=struct.pack('<4I',0,10,3,0)+struct.pack('<4I',0,10,3,12)+struct.pack('<4I',0,10,2,24); pad(b)
    for nm in (b'attr_pos\0',b'attr_norm\0',b'attr_uv0\0'):
        b+=struct.pack('<I',len(nm))+nm; pad(b)
    b+=vb; pad(b); b+=ib; pad(b)
    nm='s\0'.encode('utf-16-le')
    b+=struct.pack('<II6fIIII',len(F)*3,0,*mn,*mx,0,2,0,0); pad(b)
    b+=nm; pad(b)
    struct.pack_into('<I',b,8,len(b)-12)
    b+=struct.pack('<QII',0,1,0)
    b+=struct.pack('<IIII',555777497,1,len(b)-16,1)
    open(f'{outdir}/{p}.mesh','wb').write(b)
    info[p]={'pivote':piv[p],'vertices':len(pos),'triangulos':len(F),'kb':len(b)//1024}
print(json.dumps(info,indent=1))
