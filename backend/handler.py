import json, os, re
import boto3
from decimal import Decimal
TABLE=boto3.resource('dynamodb').Table(os.environ['TABLE'])
def response(code, body):
    return {'statusCode':code,'headers':{'content-type':'application/json','cache-control':'no-store'},'body':json.dumps(body,default=lambda x: int(x) if isinstance(x,Decimal) else str(x))}
def validate(d):
    if not isinstance(d,dict): return False
    if not all(isinstance(d.get(k),str) and 0<len(d[k])<=2000 for k in ('name','role','intro','email')): return False
    if not re.fullmatch(r'[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}',d['email']): return False
    for k in ('skills','notes','certs'):
        if not isinstance(d.get(k),list) or len(d[k])>100 or not all(isinstance(x,str) and len(x)<=2000 for x in d[k]): return False
    if not isinstance(d.get('projects'),list) or len(d['projects'])>50: return False
    for p in d['projects']:
        if not isinstance(p,dict): return False
        if not all(isinstance(p.get(k),str) and 0<len(p[k])<=4000 for k in ('title','category','placement','description','detail','repo')): return False
        if not re.fullmatch(r'[A-Za-z0-9_.-]+',p['repo']): return False
        for k in ('flow','tags'):
            if not isinstance(p.get(k),list) or len(p[k])>30 or not all(isinstance(x,str) and len(x)<=100 for x in p[k]): return False
    return True
def handler(event, context):
    method=event['requestContext']['http']['method']
    if method=='GET': return response(200,TABLE.get_item(Key={'id':'portfolio'}).get('Item',{}).get('content',{}))
    if method!='PUT': return response(405,{'error':'method'})
    claims=event['requestContext'].get('authorizer',{}).get('jwt',{}).get('claims',{})
    groups=claims.get('cognito:groups','')
    if claims.get('token_use')!='access' or 'admins' not in re.findall(r'[\w-]+',str(groups)): return response(403,{'error':'forbidden'})
    try:
        raw=event.get('body') or ''
        if len(raw)>100000: return response(413,{'error':'too large'})
        d=json.loads(raw)
        if not validate(d): return response(400,{'error':'invalid content'})
        TABLE.put_item(Item={'id':'portfolio','content':d})
        return response(200,{'ok':True})
    except (ValueError,TypeError): return response(400,{'error':'invalid JSON'})
