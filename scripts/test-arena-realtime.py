"""Local Supabase end-to-end test for scoped postgres_changes and reconnect."""
import json, os, time, uuid, requests, websocket, psycopg
from urllib.parse import urlencode

base=os.environ['API_URL']
assert base.startswith(('http://127.0.0.1:','http://localhost:'))
key=os.environ['ANON_KEY']
admin=os.environ['SERVICE_ROLE_KEY']
def account(tag):
    p={'email':tag+'@arena-test.invalid','password':str(uuid.uuid4())+'!'}
    r=requests.post(base+'/auth/v1/admin/users',headers={'apikey':admin,'Authorization':'Bearer '+admin},json={**p,'email_confirm':True},timeout=15)
    r.raise_for_status()
    r=requests.post(base+'/auth/v1/token?grant_type=password',headers={'apikey':key},json=p,timeout=15)
    r.raise_for_status()
    return r.json()
def rpc(who,kind,data):
    r=requests.post(base+'/rest/v1/rpc/agc_arena_match',headers={'apikey':key,'Authorization':'Bearer '+who['access_token']},json={'action':kind,'data':data},timeout=12)
    assert r.ok,(kind,r.text)
    return r.json()
def subscribe(user,e):
    ws=websocket.create_connection(base.replace('http:','ws:')+'/realtime/v1/websocket?'+urlencode({'apikey':key,'vsn':'1.0.0'}),timeout=12)
    ws.send(json.dumps({'topic':'realtime:arena-'+e,'event':'phx_join','ref':'1','payload':{'access_token':user['access_token'],'config':{'broadcast':{'self':False},'presence':{'key':''},'postgres_changes':[{'event':'UPDATE','schema':'public','table':'agc_arena_pulse','filter':'event=eq.'+e}]}}}))
    deadline=time.monotonic()+20
    while time.monotonic()<deadline:
        msg=json.loads(ws.recv())
        if msg['event']=='phx_reply':assert msg['payload']['status']=='ok',msg['payload']
        if msg['event']=='system':
            assert msg['payload']['status']=='ok',msg['payload']
            return ws
    raise AssertionError('subscription timeout')
def pulse(ws,e):
    while True:
        msg=json.loads(ws.recv())
        if msg['event']=='postgres_changes':
            assert msg['payload']['data']['record']['event']==e
            return
a,b=account('host'),account('player')
with psycopg.connect(os.environ['DB_URL'],autocommit=True) as db:
    db.execute('insert into arena2035.organizer values (%s)',(a['user']['id'],))
cfg={'title':'Realtime E2E','mode':'TEAM CTF','teams':2,'seats':5,'minutes':30,'missions':[26],'guests':True}
e=rpc(a,'create',{'config':cfg})['id']
state=rpc(a,'state',{'id':e})
rpc(b,'join',{'code':state['join_code'],'nick':'Delta'})
for seq in range(2):
    ws=subscribe(b,e)
    time.sleep(2.1)
    started=time.monotonic()
    rpc(a,'notice',{'id':e,'text':'update-'+str(seq)})
    pulse(ws,e)
    assert any(x['detail']=='update-'+str(seq) for x in rpc(b,'state',{'id':e})['chat'])
    print('REALTIME_COMMIT_TO_REFRESH_MS',seq,round((time.monotonic()-started)*1000,1))
    ws.close()
