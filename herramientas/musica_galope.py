# Galope original para la carrera (composición y síntesis propias, sin derechos de terceros).
import numpy as np, wave, sys
SR=44100; BPM=168; BEAT=60/BPM; S16=BEAT/4
def f(m): return 440*2**((m-69)/12)
# melodía: por compás, 2 tiempos x (16avo, 16avo, 8vo). 0 = silencio
A=[[(69,69,69),(69,69,74)],[(69,69,69),(69,69,78)],[(76,76,76),(76,76,73)],[(74,74,78),(81,81,0)],
   [(69,69,69),(69,69,74)],[(71,71,71),(71,74,79)],[(78,78,76),(73,71,69)],[(74,74,74),(74,0,0)]]
B=[[(71,74,79),(78,76,74)],[(78,74,69),(74,78,81)],[(79,76,73),(76,79,81)],[(78,74,78),(74,0,0)],
   [(79,79,79),(78,78,78)],[(76,76,76),(74,74,74)],[(73,73,76),(73,71,69)],[(71,73,76),(79,81,0)]]
acA=['D','D','A7','D','D','G','A7','D']; acB=['G','D','A7','D','G','D','Em','A7']
ACORDES={'D':(50,[62,66,69]),'G':(43,[62,67,71]),'A7':(45,[61,64,67]),'Em':(40,[59,64,67])}
QUINTA={'D':57,'G':50,'A7':52,'Em':47}
forma=[(A,acA,0),(B,acB,0),(A,acA,12),(B,acB,12)]   # segunda vuelta: melodía duplicada a la octava
compases=sum(len(m) for m,_,_ in forma); N=int(round(compases*2*BEAT*SR))
mix=np.zeros(N)
def env(n,a=0.005,d=0.08,s=0.6,r=0.05):
    t=np.arange(n)/SR; e=np.minimum(1,t/a); dur=n/SR
    e*=np.where(t<a+d, 1-(1-s)*np.clip((t-a)/d,0,1), s)
    e*=np.clip((dur-t)/r,0,1); return e
def poner(sig,t0):
    i=int(round(t0*SR)); idx=(np.arange(len(sig))+i)%N; np.add.at(mix,idx,sig)   # circular: loop sin cortes
def tono(m,dur,arm,amp,**k):
    n=int(dur*SR); t=np.arange(n)/SR; fr=f(m)*(1+0.003*np.sin(2*np.pi*5.5*t)); ph=2*np.pi*np.cumsum(fr)/SR
    s=sum(a*np.sin(h*ph) for h,a in arm); return amp*s*env(n,**k)
BRONCE=[(h,1/h) for h in range(1,9)]
CUADRADA=[(h,1/h) for h in (1,3,5,7)]
TRIANG=[(1,1),(3,-1/9),(5,1/25)]
rng=np.random.default_rng(7)
def ruido(dur,amp,lp=0.3):
    n=int(dur*SR); x=rng.standard_normal(n); y=np.empty(n); acc=0
    for i in range(n): acc+=lp*(x[i]-acc); y[i]=x[i]-acc   # pasa-altos simple
    return amp*y*np.exp(-np.arange(n)/SR/0.04)
SNARE=ruido(0.12,0.18,0.15); HAT=ruido(0.04,0.05,0.6)*np.exp(-np.arange(int(0.04*SR))/SR/0.01)
def bombo(): 
    n=int(0.18*SR); t=np.arange(n)/SR; fr=50+90*np.exp(-t/0.03)
    return 0.55*np.sin(2*np.pi*np.cumsum(fr)/SR)*np.exp(-t/0.09)
KICK=bombo()
t=0.0
for melo,acs,oct in forma:
    for bar,ac in zip(melo,acs):
        raiz,triada=ACORDES[ac]
        # bajo oom-pah
        poner(tono(raiz,BEAT*0.8,TRIANG,0.35,d=0.1,s=0.5),t)
        poner(tono(QUINTA[ac]-12 if QUINTA[ac]>55 else QUINTA[ac],BEAT*0.8,TRIANG,0.32,d=0.1,s=0.5),t+BEAT)
        for b in range(2):
            tb=t+b*BEAT
            for m in triada: poner(tono(m,BEAT*0.35,CUADRADA,0.05,d=0.05,s=0.3),tb+BEAT/2)   # acordes en el contratiempo
            poner(KICK,tb); poner(SNARE,tb+BEAT/2)
            for k in range(4): poner(HAT*(1 if k%2==0 else 0.6),tb+k*S16)
            for k,(m,dur) in enumerate(zip(bar[b],(S16,S16,2*S16))):
                if m:
                    st=tb+(0,S16,2*S16)[k]
                    poner(tono(m,dur*0.92,BRONCE,0.16,d=0.06,s=0.7,r=0.02),st)
                    if oct: poner(tono(m+oct,dur*0.92,BRONCE,0.07,d=0.06,s=0.7,r=0.02),st)
        t+=2*BEAT
mix=np.tanh(mix*1.3); mix/=np.abs(mix).max()*1.05
out=sys.argv[1]
with wave.open(out,'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix*32767).astype('<i2').tobytes())
print('dur %.1fs'%(N/SR))
