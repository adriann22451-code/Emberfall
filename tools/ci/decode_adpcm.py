import os, json, wave, struct, sys
STEP=[7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767]
IDX=[-1,-1,-1,-1,2,4,6,8]
def decode(data, high_first):
    pred=0; idx=0; out=[]
    nibbles=[]
    for b in data:
        nibbles += [b>>4, b&15] if high_first else [b&15, b>>4]
    for n in nibbles:
        step=STEP[idx]
        diff=step>>3
        if n&4: diff+=step
        if n&2: diff+=step>>1
        if n&1: diff+=step>>2
        pred += -diff if n&8 else diff
        pred=max(-32768,min(32767,pred))
        idx=max(0,min(88,idx+IDX[n&7]))
        out.append(pred)
    return out
def roughness(s):
    return sum(abs(s[i]-s[i-1]) for i in range(1,len(s)))/max(1,len(s))
root=sys.argv[1]
for dirpath,_,files in os.walk(os.path.join(root,'assets')):
    for fn in files:
        if not fn.endswith('.wav.adpcm'): continue
        base=os.path.join(dirpath,fn[:-len('.adpcm')])
        meta=json.load(open(base+'.adpcm.json'))
        data=open(os.path.join(dirpath,fn),'rb').read()
        cands=[decode(data,False),decode(data,True)]
        samples=min(cands,key=roughness)
        print(base,'rough low-first',round(roughness(cands[0])),'high-first',round(roughness(cands[1])),'samples',len(samples))
        with wave.open(base,'wb') as w:
            w.setnchannels(2 if meta['stereo'] else 1); w.setsampwidth(2); w.setframerate(meta['mix_rate'])
            w.writeframes(b''.join(struct.pack('<h',s) for s in samples))
        os.remove(os.path.join(dirpath,fn)); os.remove(base+'.adpcm.json')
        # remove stub import + sample binary
        imp=os.path.join(root,meta['import'].removeprefix('res://'))
        sample=os.path.join(root,meta['sample'].removeprefix('res://'))
        for p in (imp,sample):
            if os.path.exists(p): os.remove(p)
