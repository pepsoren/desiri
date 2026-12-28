"""ring.py FILE.wav ...: the one note that stands out of what is left 60-360 ms after a blow, and how far. From about 20 dB on
people hear a bell (or, near 300 Hz and short, a block of wood) where iron was meant. anka.py `dead` presses such notes down."""
import sys,numpy as np,soundfile as sf
SR=48000
for f in sys.argv[1:]:
    a,_=sf.read(f); a=a.mean(1) if a.ndim==2 else a; p=np.argmax(np.abs(a)); x=a[p+int(.06*SR):p+int(.36*SR)]
    if len(x)<4000: continue
    P=20*np.log10(np.abs(np.fft.rfft(x*np.hanning(len(x)),SR))+1e-9); F=np.arange(len(P)); m=(F>250)&(F<6000); k=np.argmax(np.where(m,P,-999)); med=np.median(P[max(0,k-200):k+200]); b=20*np.log10(np.sqrt(np.mean(x**2))/np.abs(a).max()+1e-9)
    print(f'{f.split("/")[-1]:24s} {k:5d} Hz stands {P[k]-med:3.0f} dB, tail {b:4.0f}')
