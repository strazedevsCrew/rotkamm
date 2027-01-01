from pathlib import Path
import numpy as np
import csv,sys
def analyze(label):
    src=Path(__file__).parent/('p-'+label+'.csv')
    cases={}
    for row in csv.DictReader(src.open('r',encoding='utf8')):
        if row.get('clock') and int(row["i"])>=36:
            cases.setdefault(row['case'],[]).append([float(v) for v in list(row.values())[1:]])
    fails=[]
    for case,rows in cases.items():
        if len(rows)<20:continue
        i,s,ms,step,rc,rg,mc,mg,dc,tris,mem,probe,mirror,draw,spec,v,actual,expected,clock=np.array(rows).T
        ts=np.percentile(ms,[50,95,99,100])
        q=np.percentile(rg,[50,95])
        valid=v>19.
        var=actual[valid]/expected[valid]
        print(("%-11s %8s n%4d fps %5.1f p50/95/99/max %4.1f %4.1f %4.1f %5.1f >25/33 %3d/%2d update %4.1f cpu %4.1f gpu %4.1f/%4.1f mirror %3.1f/%3.1f dc %4d tris %4.1fM motion %4.1f%%")%(label,case,len(ms),1000/ms.mean(),*ts,(ms>25.).sum(),(ms>33.).sum(),np.percentile(step,95),np.mean(rc),*q,mc.mean(),mg.mean(),dc.mean(),tris.mean()/1.e6,(np.std(var)*100. if len(var) else 0)))
        if '--detail' in sys.argv:
            print("  slowest",[(int(i[j]),round(float(ms[j]),1)) for j in np.argsort(ms)[-6:]],'compile',int(draw[-1]-draw[0]),int(spec[-1]-spec[0]),'vram %.0f'%mem[-1])
            for name,col in [('probe',probe),('mirror',mirror)]:
                on=np.where(col)[0];on=on[on<len(ms)-12]
                if not len(on):continue
                print(' ',name,len(on),'following ms',np.round([ms[on+k].mean() for k in range(12)],1),'dc',np.round([dc[on+k].mean() for k in range(9)]).astype(int))
        if '--forest' in sys.argv and (np.median(tris)>7.0e6 or np.mean(ms)>13.75):fails.append((case,'costly forest and shadow passes'))
        if '--motion' in sys.argv and (not len(var) or np.mean(abs(var-1)>.055)>.01):fails.append((case,'uneven visual travel'))
        if '--60' in sys.argv and (np.mean(ms)>16.667 or ts[1]>20. or (ms>33.).mean()>.005):fails.append((case,'missed frame budget'))
    if fails:print("FAILURES",fails)
    if not cases:raise ValueError(src)
    return fails
if __name__=='__main__':
    errors=[]
    for label in sys.argv[1:]:
        if not label.startswith('--'):errors.extend(analyze(label))
    sys.exit(1 if errors else 0)
