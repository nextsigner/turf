# Dibuja en la PC (sin Qt) el circuito de la carrera de autos, parecido a como lo hace el juego: sirve para
# probar cambios sin el celular y lo usa podio.py para armar los reflejos de la toma del ganador.
# Uso: from escena import circuito; circuito('galvez', 3600, 0).save('prueba.png')   (desde la raíz del repo)
import numpy as np, ctypes, struct, re, os, json, sys, subprocess, tempfile
from PIL import Image
_so = os.path.join(tempfile.gettempdir(), 'rasterizador.so')
subprocess.run(['g++', '-O3', '-march=native', '-ffast-math', '-w', '-shared', '-fPIC', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rasterizador.cpp'), '-o', _so], check=True); L_ = ctypes.CDLL(_so)
fp=ctypes.POINTER(ctypes.c_float); ip=ctypes.POINTER(ctypes.c_int); A=lambda a:np.ascontiguousarray(a,np.float32).ctypes.data_as(fp)
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); hx=lambda s:lin(np.array([int(s[i:i+2],16)/255 for i in (1,3,5)]))
def malla(p):
    b=open(p,'rb').read(); h=struct.unpack('<14I',b[12:68]); ne,st,nv,ni=h[1],h[2],h[4],h[7]; o=68+16*ne; pad=lambda o:o+4-o%4
    o=pad(o); nm=[]
    for _ in range(ne): n=struct.unpack('<I',b[o:o+4])[0]; nm.append(b[o+4:o+3+n].decode()); o=pad(o+4+n)
    v=np.frombuffer(b,'<f4',nv//4,o).reshape(-1,st//4); o=pad(o+nv); F=np.frombuffer(b,'<u2',ni//2,o).reshape(-1,3).astype(np.int32)
    c=v[:,8:12] if 'attr_color' in nm else np.ones((len(v),4),np.float32); return v[:,:3],v[:,3:6],v[:,6:8],c,F
_t={}
def tex(p,srgb=True):
    if p is None: return -1
    if p not in _t:
        a=np.asarray(Image.open(p).convert('RGBA')).astype(float)/255; a=a.copy()
        if srgb: a[...,:3]=lin(a[...,:3])
        _t[p]=L_.tex(A(a),a.shape[1],a.shape[0])
    return _t[p]
def inst(p):
    s=open(p).read(); r=[]
    for m in re.finditer(r'position="(\S+) (\S+) (\S+)" eulerRotation="0 (\S+) 0" scale="(\S+) (\S+) (\S+)" color="(#\w+)"',s): r.append((*map(float,m.groups()[:7]),hx(m[8])))
    return r
class Esc:
    def __init__(s,cielo,cam,tgt,fov,W=1280,H=720,C=None):
        s.W,s.H=2*W,2*H; c=np.array(cam,float); d=np.array(tgt,float)-c; d/=np.linalg.norm(d); r=np.cross(d,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,d); s.c=c; s.cam=np.r_[c,r,u,d]; s.f=s.H/2/np.tan(np.radians(fov)/2)
        s.img=np.zeros((s.H,s.W,3),np.float32); s.Z=np.zeros((s.H,s.W),np.float32); s.geo=None; s.L=C['L'][cielo]; s.fog=C['fog'][cielo]; s.ci=cielo
    def d(s,m,t=None,base=(1,1,1),rough=.9,spec=1,unlit=0,modo=0,cut=.4,env=-1,envk=1,rt=-1,rs=1,T=None):
        p,n,u,c,F=m
        if T is not None: yw,esc,tr=T; a=np.radians(yw); R=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]); p=(p*esc)@R.T+tr; n=n@R.T
        L_.dib(s.img.ctypes.data_as(fp),s.Z.ctypes.data_as(fp),s.W,s.H,A(s.cam),ctypes.c_float(s.f),A(p),A(n),A(u),A(c),np.ascontiguousarray(F,np.int32).ctypes.data_as(ip),len(F),t if isinstance(t,int) else tex(t),A(s.L),A(s.fog),A(np.array([*base,rough,spec,unlit,modo,cut,env,envk,rt,rs])),ctypes.c_float(0))
    def cielo_(s,ruta):
        a=lin(np.asarray(Image.open(ruta).convert('RGB'))/255.); h,w=a.shape[:2]; y,x=np.mgrid[0:s.H,0:s.W]; r,u,d=s.cam[3:6],s.cam[6:9],s.cam[9:12]; v=d+((x+.5-s.W/2)/s.f)[...,None]*r-((y+.5-s.H/2)/s.f)[...,None]*u; v/=np.linalg.norm(v,axis=2,keepdims=True)
        U=(-np.arctan2(v[...,2],v[...,0])/(2*np.pi)+.75)%1; V=.5-np.arcsin(v[...,1])/np.pi; m=s.Z==0; s.geo=~m; s.img[m]=(1-np.exp(-a[np.clip((V*h).astype(int),0,h-1),(U*w).astype(int)%w]))[m]
    def fin(s):
        o=np.clip(s.img,0,1); o=np.where(o<=.0031308,o*12.92,1.055*o**(1/2.4)-.055); return Image.fromarray((o*255).astype(np.uint8)).resize((s.W//2,s.H//2),Image.BOX)
def ldir(x,y):
    x,y=np.radians(x),np.radians(y); d=np.array([0,np.sin(x),-np.cos(x)]); return -np.array([d[2]*np.sin(y),d[1],d[2]*np.cos(y)])
LZ=dict(col=["#fff4e4","#ffb27a","#c8d4ff","#eef2f6","#dfe6ee"],br=[1.2,1,.75,.9,.5],x=[-50,-20,-55,-60,-65],y=[-60,-75,40,-60,-60],rc=["#c8d8ff","#8090d0","#6070b0","#dde4ec","#c8d2dc"],rb=[.45,.4,.45,.55,.5])
BR={0:'#b4cbdd',1:'#d08a5c',2:'#1c2740',3:'#b9c0c8',4:'#79828b'}
CFG=dict(L=[np.r_[ldir(LZ['x'][i],LZ['y'][i]),hx(LZ['col'][i])*LZ['br'][i],ldir(-25,120),hx(LZ['rc'][i])*LZ['rb'][i],[.11]*3] for i in range(5)],
 fog=[np.r_[[1800,9000,1.0,.80] if i!=4 else [700,6000,.9,.92],hx(BR[i])] for i in range(5)])
JS={}
for a in re.split(r'\{ nombre: ',open('circuito.js').read())[1:]:
    g=lambda k:json.loads(re.search(r'\b'+k+r': (\[[^\]]*\])',a)[1]); JS[re.match(r'"(\w+)"',a)[1]]=dict(X=np.array(g('X')),Z=np.array(g('Z')),TX=np.array(g('TX')),TZ=np.array(g('TZ')),paso=float(re.search(r'paso: ([\d.]+)',a)[1]),s0=float(re.search(r's0: ([\d.]+)',a)[1]),meta=float(re.search(r'meta: ([\d.]+)',a)[1]),torres=json.loads(re.search(r'torres: (\[.*\]) \}',a)[1]))
def autos_(E,J,s,nums=(1,2,3,4,5),lluvia=False):
    for k,num in enumerate(nums):
        i=int((s+J['s0']-k*95)/J['paso'])%len(J['X']); o=(-100,50,-40,90,0)[k%5]; x=J['X'][i]+J['TZ'][i]*o; z=J['Z'][i]-J['TX'][i]*o; yw=np.degrees(np.arctan2(J['TX'][i],J['TZ'][i])); md=f'auto{(num-1)%4+1}'
        for nm in ['carroceria']+[f'rueda{q}' for q in range(4)]:
            m=malla(f'auto/{md}/{nm}.mesh'); off=np.zeros(3)
            if nm!='carroceria': off=np.array(json.load(open('auto/modelos.json'))[md]['ruedas'][int(nm[-1])])
            p=(m[0]+off,)+m[1:]; E.d(p,f'auto/pintura{num}.jpg',rough=.3,T=(yw,1,np.array([x,0,z])),env=tex(f'cielo/autos{E.ci}.jpg'),envk=1.5)
def circuito(nom,s,cielo,dist=660,vista=None,n=5,autos=True,W=1280,H=720,fov=45,ele=52,gente=False,crudo=False,nums=(1,2,3,4,5)):
    J=JS[nom]; i=int((s+J['s0'])/J['paso'])%len(J['X']); x,z=J['X'][i],J['Z'][i]; a=np.radians(ele)
    if nom=='recta': z+=-(125-25*n)
    cam,tgt=((x,20+dist*np.sin(a),z+dist*np.cos(a)),(x,20,z)) if vista is None else vista(J,i)
    E=Esc(cielo,cam,tgt,fov,W,H,CFG); dd='noche' if cielo==2 else 'dia'; B=f'pista/{nom}/{dd}/'; R=(0,1,np.array([0,0,50*(n-5)])); ll=cielo==4; env=tex(f'cielo/autos{cielo}.jpg') if ll else -1
    pb=B+(f'c{n}/' if nom=='recta' else ''); os_=(.55,)*3 if ll else (1,)*3
    E.d(malla(B+'suelo.mesh'),'suelo/cesped.jpg',rough=1,base=(.8,)*3 if ll else (1,)*3)
    E.d(malla(pb+'asfalto.mesh'),'pista/asfalto.jpg',rough=.78,base=os_,env=env,envk=1.0,rt=tex('pista/asfalto_mojado.jpg',False) if ll else -1,rs=.37)
    E.d(malla(pb+'pianos.mesh'),'pista/piano.jpg',rough=.6); E.d(malla(pb+'lineas.mesh'),None,rough=.8)
    for q,t in (('grava','suelo/grava.jpg'),('objetos','pista/objetos.jpg'),('gradas',None)):
        if os.path.exists(B+q+'.mesh'): E.d(malla(B+q+'.mesh'),t,rough=.8)
    if nom=='recta': E.d(malla(B+'suelo_der.mesh'),'suelo/cesped.jpg',rough=1,T=R); E.d(malla(B+'objetos_der.mesh'),'pista/objetos.jpg',T=R)
    hj=[(malla('fondo/tronco.mesh'),None,f'fondo/autos_{nom}_troncos.xml',0),(malla('fondo/copa_hojas.mesh'),'fondo/hojas.png',f'fondo/autos_{nom}_copas.xml',1),(malla('fondo/pino_agujas.mesh'),'fondo/agujas.png',f'fondo/autos_{nom}_pinos.xml',1)]
    for m,t,xm,mo in hj:
        for a in inst(xm):
            if np.hypot(a[0]-cam[0],a[2]-cam[2])<7000: E.d(m,t,base=a[7],modo=mo,T=(a[3],np.array(a[4:7]),np.array(a[:3])))
    for a in J['torres']:
        E.d(malla('pista/torre.mesh'),None,T=(0,1,np.array([a[0],0,a[1]]))); E.d(malla('pista/focos.mesh'),None,unlit=1,base=(3,2.9,2.5) if cielo in(2,1) else (.6,)*3,T=(0,1,np.array([a[0],0,a[1]])))
    if gente:
        for q in ('cuerpos_abajo','cuerpos_arriba','cabezas','pelos'):
            m=malla('gente/'+{'cuerpos_abajo':'cuerpo_abajo','cuerpos_arriba':'cuerpo_arriba','cabezas':'cabeza','pelos':'pelo'}[q]+'.mesh')
            for a in inst(f'gradas/autos_{nom}_{q}.xml'): E.d(m,None,base=a[7],T=(a[3],np.array(a[4:7]),np.array(a[:3])))
        i=int(round((J['meta']+J['s0'])/J['paso']))%len(J['X']); T_,N_=np.array([J['TX'][i],J['TZ'][i]]),np.array([J['TZ'][i],-J['TX'][i]]); c=np.array([J['X'][i],J['Z'][i]]); yw=np.degrees(np.arctan2(T_[0],T_[1])); ce=125-25*n if nom=='recta' else 0; me=25*n+30 if nom=='recta' else 155
        for o in (ce-me,ce+me): p=c+N_*o; E.d(malla('pista/arco_pata.mesh'),None,T=(yw,1,np.array([p[0],0,p[1]])))
        ar=(np.array([[-152,112,0],[152,112,0],[152,150,0],[-152,150,0]],np.float32),np.tile(np.float32([0,0,1]),(4,1)),np.float32([[0,0],[1,0],[1,1],[0,1]]),np.ones((4,4),np.float32),np.int32([[0,1,2],[0,2,3]]))
        for g,z in ((0,6),(180,-6)): p=c+N_*ce+T_*z; E.d(ar,'pista/arco.jpg',T=(yw+g,1,np.array([p[0],0,p[1]])))
    if autos: autos_(E,J,s+160,nums)
    if os.path.exists(B+'frenadas.mesh'): E.d(malla(B+'frenadas.mesh'),None,modo=2)
    E.cielo_(f'cielo/autos{cielo}.jpg')
    if ll and not crudo:
        for yy in (-300,-1000+700-700): E.d(malla('pista/lluvia.mesh'),None,modo=2,unlit=1,T=(0,1,E.c+[0,yy,0]))
    return E if crudo else E.fin()
