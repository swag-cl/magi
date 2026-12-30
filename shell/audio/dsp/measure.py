# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Measure the audio engine: distortion, level, tone, clicks and processor use.

Usage: python3 measure.py basic|spatial|music   (after building; music reads ~/Music or its translation)
"""
import ctypes as C, numpy as np, time, os, sys
here=os.path.dirname(os.path.abspath(__file__)); L=C.CDLL(here+'/../../build/bin/ladspa/magi-dsp.so'); B=512
class H(C.Structure): _fields_=[('h',C.c_int),('a',C.c_float),('b',C.c_float)]
F=C.CFUNCTYPE
class D(C.Structure): _fields_=[('id',C.c_ulong),('label',C.c_char_p),('pr',C.c_int),('name',C.c_char_p),('mk',C.c_char_p),('cp',C.c_char_p),('n',C.c_ulong),('pd',C.POINTER(C.c_int)),('pn',C.POINTER(C.c_char_p)),('ph',C.POINTER(H)),('im',C.c_void_p),('inst',F(C.c_void_p,C.c_void_p,C.c_ulong)),('conn',F(None,C.c_void_p,C.c_ulong,C.POINTER(C.c_float))),('act',C.c_void_p),('run',F(None,C.c_void_p,C.c_ulong))]
L.ladspa_descriptor.restype=C.POINTER(D); L.ladspa_descriptor.argtypes=[C.c_ulong]; d=L.ladspa_descriptor(0).contents; names=[d.pn[i].decode() for i in range(d.n)]
def run(x,fs,cambio=None,**k):
    h=d.inst(C.addressof(d),fs); c={n:C.c_float(0) for n in names}
    for b in range(1,13): c[f'Freq {b}'].value=1000; c[f'Q {b}'].value=1
    base={'On':1,'Ratio':1,'Attack':10,'Release':100,'Ceiling':-1,'Knee':6,'Angle':30,'Limiter release':60}; base.update({a.replace('_',' '):v for a,v in k.items()})
    for a,v in base.items(): c[a].value=v
    for i,n in enumerate(names):
        if i>3: d.conn(h,i,C.byref(c[n]))
    x=np.ascontiguousarray(x,np.float32); y=np.zeros_like(x); t=0
    for s in range(0,x.shape[1]-B+1,B):
        if cambio: cambio(s,c)
        for j in range(2): d.conn(h,j,x[j,s:].ctypes.data_as(C.POINTER(C.c_float))); d.conn(h,2+j,y[j,s:].ctypes.data_as(C.POINTER(C.c_float)))
        a=time.perf_counter(); d.run(h,B); t+=time.perf_counter()-a
    return y,t/(x.shape[1]/fs)*100,c
def tone(f,a,fs,s=4): n=int(fs*s)//B*B; t=np.arange(n)/fs; return np.vstack([a*np.sin(2*np.pi*f*t)]*2)
def thdn(y,f,fs):
    z=y[0,-65536:].astype(float); t=np.arange(65536)/fs; M=np.c_[np.sin(2*np.pi*f*t),np.cos(2*np.pi*f*t),np.ones(65536)]; r=z-M@np.linalg.lstsq(M,z,rcond=None)[0]; return 20*np.log10(r.std()/z.std())
def tp(y,os=8):
    n=y.shape[1]; Y=np.fft.rfft(y[0].astype(float)); Z=np.zeros(n*os//2+1,complex); Z[:len(Y)]=Y; return 20*np.log10(np.abs(np.fft.irfft(Z,n*os)*os)[2000:-20000].max())
EQ=dict(Type_1=1,Freq_1=105,Gain_1=5,Q_1=.7,Freq_2=200,Gain_2=-3,Q_2=.8,Freq_3=1800,Gain_3=2,Q_3=2,Freq_4=3500,Gain_4=-4,Q_4=3,Freq_5=6000,Gain_5=3,Q_5=2,Type_6=2,Freq_6=10000,Gain_6=-2,Q_6=.7,Freq_7=60,Gain_7=1,Freq_8=500,Gain_8=.5,Freq_9=900,Gain_9=-1,Freq_10=12000,Gain_10=1)

def spatial():
    for fs in (44100,48000,96000):
        n=fs//B*B; f=np.fft.rfftfreq(n,1/fs); imp=np.zeros((2,n)); imp[0,64]=1; i,_,_=run(imp,fs,Spatial=1); imp[:]=0; imp[1,64]=1; j,_,_=run(imp,fs,Spatial=1); imp[0,64]=1; m,_,_=run(imp,fs,Spatial=1)
        P=abs(np.fft.rfft(i[0]))**2+abs(np.fft.rfft(j[0]))**2; ed=np.geomspace(50,15000,26); T=10*np.log10([P[(f>=a)&(f<b*1.02)].mean() for a,b in zip(ed,ed[1:])]); sim=np.abs(i[0]-j[1]).max()
        print(f'spatial {fs}: tone per third of an octave ±{abs(T-T.mean()).max():.1f} dB (deviation {T.std():.2f}), level {T.mean():.2f} dB, worst at {np.sqrt(ed[1:]*ed[:-1])[abs(T-T.mean()).argmax()]:.0f} Hz, 100 Hz–12 kHz ±{abs((T-T.mean())[(ed[:-1]>100)&(ed[1:]<12000)]).max():.1f}, symmetry {sim:.1e}, far ear {(abs(i[1]).argmax()-abs(i[0]).argmax())/fs*1000:.2f} ms later')
    fs=48000; x=tone(997,.3,fs)
    def ang(s,c): c['Angle'].value=22 if (s//(B*30))%2 else 60
    def modo(s,c): c['Spatial'].value=(s//(B*50))%3
    for nom,fn,k in (('angle',ang,{'Spatial':1}),('mode',modo,{'Crossfeed':.5})):
        y,_,_=run(x,fs,fn,**k); y=y[:,2000:]; q=np.abs(np.diff(y[0],2)); print(f'changing the {nom} while playing: largest relative jump',round(float(q.max()/np.median(np.sort(q)[-len(q)//4:])),2),'· valid values',bool(np.isfinite(y).all()))
    y,_,_=run(x,fs,Spatial=1,Room=1); print('THD+N of spatial audio with room:',round(thdn(y,997,fs),1),'dB')
def basic():
    for fs in (44100,48000,96000,192000):
        r=np.random.default_rng(1).normal(0,.1,(2,fs*4//B*B)); y,_,_=run(r,fs,On=0); igual=np.array_equal(y,r.astype(np.float32))
        y,_,_=run(tone(997,.5,fs),fs,Preamp=-6,**EQ); q=thdn(y,997,fs)
        _,cpu,_=run(r,fs,Preamp=-6,Loudness=6,Loudness_treble=2,Spatial=1,Room=.5,Comp=1,Threshold=-20,Ratio=2,Limiter=1,**EQ)
        print(f'{fs:6} Hz · off is identical: {igual} · THD+N with EQ: {q:.1f} dB · everything on: {cpu:.2f} % of a core')
    fs=48000; imp=np.zeros((2,fs*2//B*B)); imp[:,100]=1; y,_,_=run(imp,fs,**{k:v for k,v in EQ.items() if k.endswith('_4')}); R=20*np.log10(np.abs(np.fft.rfft(y[0]))); f=np.fft.rfftfreq(y.shape[1],1/fs)
    print('bell 3500 Hz −4 dB → measured', round(float(R[np.argmin(abs(f-3500))]),3),'dB')
    x=np.random.default_rng(2).normal(0,.5,(2,fs*6//B*B)); y,_,c=run(x,fs,Limiter=1,Preamp=6); print('limiter, noise at +6 dB: true peak',round(tp(y),2),'dBTP (ceiling −1) · latency',c['latency'].value/fs*1000,'ms')
    x=tone(fs/4,1.2,fs); x=np.vstack([1.2*np.sin(2*np.pi*(fs/4)*np.arange(x.shape[1])/fs+np.pi/4)]*2); y,_,_=run(x,fs,Limiter=1); print('limiter, peak between samples: true peak',round(tp(y),2),'dBTP')
    def mover(s,c):
        c['Gain 1'].value=6 if (s//(B*20))%2 else -6
    y,_,_=run(tone(997,.3,fs),fs,mover,Freq_1=300,Q_1=1); e=np.abs(np.diff(y[0],2)).max()/np.abs(np.diff(tone(997,.3*1.3,fs)[0],2)).max(); print('moving a band while playing: largest relative jump',round(float(e),2),'(1 = clean tone)')
def music():
    import subprocess,glob
    fs=48000; m=sorted(glob.glob(subprocess.run(['xdg-user-dir','MUSIC'],capture_output=True,text=True).stdout.strip()+'/**/*.*',recursive=True)); m=[x for x in m if x.lower().endswith(('.flac','.mp3','.m4a','.wav'))][:400:40]
    peor=-99
    for x in m:
        w=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-ss','60','-t','20','-i',x,'-ac','2','-ar','48000','-f','f32le','-'],capture_output=True).stdout,np.float32).reshape(-1,2).T
        if w.shape[1]<B*50: continue
        y,_,_=run(w[:,:w.shape[1]//B*B],fs,Limiter=1,Preamp=6,**EQ); peor=max(peor,tp(y))
    print(f'limiter with {len(m)} real songs at +6 dB and EQ: worst true peak {peor:.2f} dBTP')
{'basic':basic,'spatial':spatial,'music':music}[sys.argv[1]]()
