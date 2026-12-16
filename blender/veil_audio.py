"""Bake original stereo sound layers using Blender's bundled NumPy."""
import wave
from pathlib import Path
import numpy as np

OUT=Path(__file__).resolve().parents[1]/'assets/audio/veil'
OUT.mkdir(exist_ok=True,parents=True)
rate=44100
rng=np.random.default_rng(42)


class Cue:
    def __init__(self,length):
        self.mix=np.zeros((round(rate*length),2))

    def strike(self,at,hz,amp,decay,pan=0,slide=0,noise=0,attack=.003):
        dest=self.mix[round(rate*at):]
        t=np.arange(len(dest))/rate
        phase=2*np.pi*(hz*t+slide*.045*(1-np.exp(-t/.045)))
        signal=np.sin(phase)
        if noise:
            # Smoothed random modulation spreads the partial over a narrow band.
            samples=np.arange(0,len(t)+noise,noise)
            signal*=np.interp(np.arange(len(t)),samples,rng.standard_normal(len(samples)))
        env=np.exp(-t/decay)*(1-np.exp(-t/attack))
        dest[:]+=np.outer(signal*env*amp,np.sqrt([1-pan,1+pan]))

    def bell(self,at,hz,amp,decay,pan):
        for ratio,level in [(1,1),(2.004,.34),(2.99,.18),(4.18,.082),(5.39,.045)]:
            self.strike(at,hz*ratio,amp*level,decay/ratio**.55,pan)

    def save(self,name):
        dry=self.mix.copy()
        for delay,gain in [(.053,.21),(.089,.12),(.153,.09),(.218,.06)]:
            n=int(delay*rate)
            self.mix[n:]+=dry[:-n,::-1]*gain
        out=np.tanh(self.mix*1.6)
        out[-2205:]*=np.linspace(1,0,2205)[:,None]
        out*=.84/np.max(np.abs(out))
        with wave.open(str(OUT/(name+'.wav')),'wb') as wav:
            wav.setparams((2,2,rate,0,'NONE','NONE'))
            wav.writeframes((out*32767).astype('<i2').tobytes())
        print(name,round(np.sqrt(np.mean(out**2)),3))


for name,notes in [('ascend',[293.66,440,587.33,698.46,880,1174.66]),
                   ('treasure',[587.33,880,1174.66]),('relic',[440,659.25,880,1318.51,1760])]:
    big=name=='ascend'
    cue=Cue(2.42 if big else 1.36)
    for i,f in enumerate(notes):
        at=i*(.106 if big else .063)
        cue.bell(at,f,.32,.5 if big else .29,.45*(-1)**i)
        if big:
            cue.strike(at,f/2,.15,.61,attack=.048)
    cue.strike(.01,73,.65,.23,slide=145)
    cue.strike(.01,2500,.16,.19,noise=8,attack=.09)
    cue.save(name)

for i,(name,hz,slide,pulse) in enumerate([
    ('knight_sword',146,-68,1),('crimson_scythe',110,170,1),('blood_daggers',392,250,2),
    ('moonbow',440,156,1),('frost_crossbow',740,-280,3),('lightning_storm',92,435,3),
    ('hellfire_nova',65,106,1),('plague_flask',174,-122,4),('bone_minions',110,-49,2),
    ('seraphic_bell',587,0,1),('soul_orbitals',330,-160,2),('dash',165,390,1)]):
    cue=Cue(1.48 if i==9 else .72)
    for j in range(pulse):
        t=.052*j
        pan=.28*(-1)**j
        cue.strike(t,510+i*98,.38,.089,pan,slide*2,8 if i!=6 else 42,.018)
        cue.strike(t+.02,hz*1.06**j,.45,.082,-pan,slide)
        cue.strike(t+.025,69,.38,.073,slide=80)
    if i in (0,1,2,3,4,9,10):
        cue.bell(.032,hz*(4 if i<2 else 1),.43,.44 if i==9 else .135,-.19)
    if i in (5,6,8):
        for j in range(13):
            cue.strike(.012*j,220+3000*rng.random(),.28,.031,rng.uniform(-.6,.6),noise=4)
    cue.save(name)
