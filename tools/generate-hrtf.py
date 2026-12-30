# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Write shell/audio/dsp/hrtf.h: two speakers heard by a head, levelled in tone.

Usage: python3 generate-hrtf.py D1_48K_24bit_256tap_FIR_SOFA.sofa hrtf.h
The SOFA file comes from the SADIE II database (D1_HRIR_SOFA.zip); needs libmysofa.
"""
import ctypes as C, numpy as np, sys
L=C.CDLL('libmysofa.so.1'); L.mysofa_open.restype=C.c_void_p; L.mysofa_open.argtypes=[C.c_char_p,C.c_float,C.POINTER(C.c_int),C.POINTER(C.c_int)]
n=C.c_int();e=C.c_int(); h=L.mysofa_open(sys.argv[1].encode(),48000,C.byref(n),C.byref(e)); assert h,e.value
F=C.POINTER(C.c_float); L.mysofa_getfilter_float.argtypes=[C.c_void_p]+[C.c_float]*3+[F,F]+[F,F]; N=192; ANG=[22,30,45,60]; out=[]; NF=8192; f=np.fft.rfftfreq(NF,1/48000)
def smooth(P):
    r=np.empty_like(P); c=np.r_[0,np.cumsum(P)]
    for i in range(len(P)): a=max(0,int(i*2**(-1/12))); b=min(len(P),max(i+1,int(np.ceil(i*2**(1/12)))+1)); r[i]=(c[b]-c[a])/(b-a)
    return r
for a in ANG:
    l=np.zeros(n.value,np.float32); r=l.copy(); dl=C.c_float(); dr=C.c_float(); t=np.radians(a)
    L.mysofa_getfilter_float(h,np.cos(t)*1.2,np.sin(t)*1.2,0,l.ctypes.data_as(F),r.ctypes.data_as(F),C.byref(dl),C.byref(dr))   # +y is the left
    pad=lambda x,d: np.r_[np.zeros(int(round(d*48000))),x,np.zeros(64)][:n.value+48] if d else np.r_[x,np.zeros(48)]
    i,c=pad(l,dl.value).astype(float),pad(r,dr.value).astype(float); on=max(0,int(np.argmax(np.abs(i)>.05*np.abs(i).max()))-6); i=i[on:][:N];c=c[on:][:N]
    w=np.ones(N); w[-32:]=np.cos(np.linspace(0,np.pi/2,32))**2; i=np.resize(np.r_[i,np.zeros(N)],N)*w; c=np.resize(np.r_[c,np.zeros(N)],N)*w
    I,K=np.fft.rfft(i,NF),np.fft.rfft(c,NF); # both ears together stay flat: space without a change of tone
    res=[i,c]
    for v in range(40):                                          # in small steps, always measuring the shortened filter
        I,K=np.fft.rfft(res[0],NF),np.fft.rfft(res[1],NF); S=smooth(abs(I)**2+abs(K)**2); m=-.5*np.log(np.interp(np.clip(f,45,15000),f,S)); m=np.clip(m,-.5,.5) if v else m
        cep=np.fft.irfft(m*(.6 if v else 1),NF); cep[1:NF//2]*=2; cep[NF//2+1:]=0; Q=np.exp(np.fft.rfft(cep)); res=[np.fft.irfft(X*Q,NF)[:N]*w for X in (I,K)]
    I,K=np.fft.rfft(res[0],NF),np.fft.rfft(res[1],NF); S=abs(I)**2+abs(K)**2; b=(f>40)&(f<16000); d=10*np.log10(smooth(S)[b]); print(a,'° N',n.value,'· tone deviation',round(float(d.std()),2),'dB · mono 100 Hz',round(20*np.log10(abs((I+K)[17])),1),'· far ear delay',round((np.argmax(abs(res[1]))-np.argmax(abs(res[0])))/48,2),'ms')
    out.append(res)
s='// SPDX-FileCopyrightText: 2018 University of York\n// SPDX-License-Identifier: Apache-2.0\n// Derived from the SADIE II database, subject D1 (Neumann KU 100), https://doi.org/10.5281/zenodo.12092466\n// Aligned, shortened and levelled in tone by tools/generate-hrtf.py\nconstexpr int HN = %d, HA = %d; constexpr double HANG[HA] = {%s};\nstatic const float HRTF[HA][2][HN] = {\n'%(N,len(ANG),', '.join(map(str,ANG)))
s+=',\n'.join('{'+',\n '.join('{'+','.join('%.6gf'%v if '.' in '%.6g'%v or 'e' in '%.6g'%v else '%.6g.f'%v for v in y)+'}' for y in r)+'}' for r in out)+'};\n'; open(sys.argv[2],'w').write(s)
