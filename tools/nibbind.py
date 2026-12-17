# list bindings, outlets and actions of a compiled nib; usage: nibbind.py file.nib
import plistlib,sys
p=plistlib.load(open(sys.argv[1],'rb')); o=p['$objects']; U=plistlib.UID
d=lambda x:o[x.data] if isinstance(x,U) else x
def cn(x):
    x=d(x)
    if isinstance(x,dict) and '$class' in x:
        n=d(d(x['$class'])['$classname']); return d(x.get('NSClassName',n)) if n in('NSClassSwapper','NSCustomObject','NSCustomView') else n
    return str(x)[:30]
for i,x in enumerate(o):
    if isinstance(x,dict) and '$class' in x:
        c=cn(x)
        if c=='NSNibBindingConnector': 
            op=d(x.get('NSOptions')); ex=[cn(v)+':'+str(d(v))[:40] for v in op.get('NS.objects',[])] if isinstance(op,dict) else ''
            print('BIND',cn(x['NSSource']),x['NSSource'].data if isinstance(x['NSSource'],U) else '', d(x['NSBinding']),'->',cn(x['NSDestination']),x['NSDestination'].data,d(x['NSKeyPath']),ex)
        elif 'NSDestination' in x and 'NSSource' in x and c in('NSNibOutletConnector','NSNibControlConnector','NSNibConnector'): print(c[5:9],cn(x['NSSource']),x['NSSource'].data,d(x.get('NSLabel')),'->',cn(x['NSDestination']),x['NSDestination'].data)
