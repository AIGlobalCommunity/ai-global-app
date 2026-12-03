"""Isolated PostgREST load and browser checks. Requires a fresh local-only database."""
import concurrent.futures as cf
import io, json, os, statistics, threading, time, uuid
from pathlib import Path
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import jwt, psycopg, requests

REST='http://127.0.0.1:54321'
DB='postgresql://postgres:local-arena@127.0.0.1:54322/postgres'
SECRET='local-only-arena-test-secret-01234567890123456789'
uid=lambda: str(uuid.uuid4())
local=threading.local()
def rpc(user,action,data=None,ok=True):
    if not hasattr(local,'s'): local.s=requests.Session()
    token=jwt.encode({'sub':user,'role':'authenticated','exp':int(time.time())+3600},SECRET,algorithm='HS256')
    r=local.s.post(REST+'/rpc/agc_arena_match',json={'action':action,'data':data or {}},headers={'Authorization':'Bearer '+token},timeout=60)
    if ok: assert r.ok,(action,r.status_code,r.text)
    else: assert not r.ok,(action,r.text)
    return r.json()
def metrics(v):
    return {'n':len(v),'p50_ms':round(statistics.median(v),1),'p95_ms':round(sorted(v)[int(.95*(len(v)-1))],1),'max_ms':round(max(v),1)}
def wave(n,fn):
    barrier=threading.Barrier(n)
    def work(i):
        barrier.wait(30)
        t=time.perf_counter()
        value=fn(i)
        return (time.perf_counter()-t)*1000,value
    with cf.ThreadPoolExecutor(max_workers=n) as pool: res=list(pool.map(work,range(n)))
    return metrics([r[0] for r in res]),[r[1] for r in res]
def browser(e,host,user,code,public):
    from playwright.sync_api import sync_playwright
    import shutil,zxingcpp
    from PIL import Image
    root=Path('web').resolve()
    server=ThreadingHTTPServer(('127.0.0.1',0),partial(SimpleHTTPRequestHandler,directory=str(root)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    origin=f'http://127.0.0.1:{server.server_port}'
    with sync_playwright() as pw:
        b=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),args=['--no-sandbox'])
        for w in (360,768,1440):
            page=b.new_page(viewport={'width':w,'height':900})
            errors=[]
            page.on('pageerror',lambda err:errors.append(str(err)))
            token=jwt.encode({'sub':host,'role':'authenticated','exp':int(time.time())+3600},SECRET,algorithm='HS256')
            page.add_init_script('localStorage.setItem("supabase.auth.token",'+json.dumps(json.dumps({'access_token':token}))+')')
            def intercept(route):
                payload=route.request.post_data_json
                headers={'Authorization':'Bearer '+token} if payload['action']!='spectate' else {}
                r=requests.post(REST+'/rpc/agc_arena_match',json=payload,headers=headers,timeout=20)
                route.fulfill(status=r.status_code,content_type='application/json',body=r.content)
            page.route('**/rest/v1/rpc/*',intercept)
            page.goto(origin+'/genesis-ctf-arena.html?event='+e)
            page.get_by_role('heading',name='Tournament Command Center').wait_for()
            qr=page.locator('details').filter(has=page.locator('summary',has_text='Zaproszenie')).first
            qr.locator('summary').click()
            pixels=Image.open(io.BytesIO(qr.locator('canvas').screenshot()))
            decoded=zxingcpp.read_barcode(pixels)
            assert decoded and '?join=' in decoded.text
            page.goto(decoded.text)
            page.get_by_role('button',name='Dołącz do lobby').wait_for()
            page.goto(origin+'/genesis-ctf-arena.html?watch='+public)
            page.get_by_role('heading',name='Ekran publiczny').wait_for()
            assert page.evaluate('document.documentElement.scrollWidth<=innerWidth+1')
            assert not errors,errors
            page.close()
        # Actual guest RPC, without a Supabase Auth session.
        guest_event=rpc(host,'create',{'config':{'title':'Guest QR','mode':'TEAM CTF','minutes':5,'teams':1,'seats':2,'missions':[26],'guests':True}})['id']
        invite=rpc(host,'state',{'id':guest_event})['join_code']
        guest_page=b.new_page(viewport={'width':390,'height':840})
        def guest_proxy(route):
            fn=route.request.url.split('/')[-1]
            assert fn=='agc_arena_guest',fn
            resp=requests.post(REST+'/rpc/'+fn,json=route.request.post_data_json,timeout=15)
            route.fulfill(status=resp.status_code,content_type='application/json',body=resp.content)
        guest_page.route('**/rest/v1/rpc/*',guest_proxy)
        guest_page.goto(origin+'/genesis-ctf-arena.html?join='+invite)
        guest_page.get_by_label('Pseudonim').fill('Guest-QR')
        guest_page.get_by_role('button',name='Dołącz do lobby').click()
        guest_page.get_by_role('heading',name='Stanowisko uczestnika').wait_for()
        guest_page.reload()
        guest_page.get_by_role('heading',name='Stanowisko uczestnika').wait_for()
        guest_page.get_by_role('heading',name='Oczekiwanie na start').wait_for()
        assert guest_page.locator('.division-card').count()==0
        assert guest_page.evaluate("performance.getEntriesByType('resource').every(r=>!r.name.includes('genesis-case-workbench.js'))")
        rpc(host,'start',{'id':guest_event})
        guest_page.get_by_role('heading',name='Katalog misji · Jeopardy').wait_for(timeout=20000)
        for width in (360,768,1440):
            guest_page.set_viewport_size({'width':width,'height':900})
            assert guest_page.locator('.division-card').count()==14
            assert guest_page.evaluate('document.documentElement.scrollWidth<=innerWidth+1')
        guest_page.locator('.division-card').filter(has_text='Ukończone 0 / 1').first.click()
        guest_page.get_by_role('button',name='← Wróć do kategorii misji').wait_for()
        guest_page.get_by_role('button',name='Otwórz misję',exact=True).click(timeout=20000)
        guest_page.get_by_role('button',name='← Wróć do katalogu').wait_for()
        guest_page.locator('#play [data-integrity-region] h2').evaluate('''node=>{
            const r=document.createRange();r.selectNodeContents(node);
            const s=getSelection();s.removeAllRanges();s.addRange(r)
        }''')
        guest_page.keyboard.press('Control+x')
        guest_page.get_by_text('Do rozliczenia z kolejnych punktów: 10 pkt.',exact=False).wait_for()
        guest_page.get_by_role('button',name='← Wróć do katalogu').click()
        guest_page.get_by_role('heading',name='Katalog misji · Jeopardy').wait_for()
        guest_page.close()
        b.close()
    server.shutdown()
def main():
    results=[]
    with psycopg.connect(DB,autocommit=True) as db:
        host=uid()
        db.execute('insert into auth.users(id,is_anonymous,email_confirmed_at) values (%s,false,now())',(host,))
        db.execute('insert into arena2035.organizer values (%s)',(host,))
        for count in (4,8,16,32):
            n=count*5
            users=[uid() for _ in range(n+1)]
            with db.cursor() as cur: cur.executemany('insert into auth.users(id,is_anonymous,email_confirmed_at) values (%s,false,now())',[(x,) for x in users])
            cfg=dict(title=f'Arena {n}',mode='TOURNAMENT',teams=count,seats=5,minutes=30,missions=[26],ranking=True,publicBoard=True,passport=True)
            eid=rpc(host,'create',{'config':cfg})['id']
            state=rpc(host,'state',{'id':eid})
            teams=state['teams'];code=state['join_code']
            join,_=wave(n-1,lambda i:rpc(users[i],'join',{'code':teams[i//5]['code'],'nick':'P'+str(i)}))
            def race(i):
                try:
                    rpc(users[n-1+i],'join',{'code':teams[-1]['code'],'nick':'Race'+str(i)})
                    return True
                except AssertionError as ex:
                    assert 'Brak wolnego miejsca' in str(ex),ex
                    return False
            _,race_results=wave(2,race);assert sum(race_results)==1
            if not race_results[0]: users[n-1]=users[n]
            if count==4: browser(eid,host,users[0],code,state['spectator'])
            rpc(host,'start',{'id':eid})
            opening,_=wave(n,lambda i:rpc(users[i],'open',{'id':eid,'mission':26}))
            copylat,charges=wave(n,lambda i:rpc(users[i],'copy',{'id':eid,'mission':26,'request':uid()}))
            assert all(x.get('pending')==10 and x['points']==0 for x in charges)
            keys=dict(db.execute("select team::text,arena2035.case_data(mission,secret)->'answers' from arena2035.instance where mission=26 and team in(select id from arena2035.team where event=%s)",(eid,)).fetchall())
            stage_lat=[]
            for stage in (1,2,3):
                lat,answers=wave(n,lambda i:rpc(users[i],'answer',{'id':eid,'mission':26,'stage':stage,'answer':keys[teams[i//5]['id']][stage-1],'request':uid()}))
                assert all(x['accepted'] for x in answers)
                stage_lat.append(lat)
            flaglat,_=wave(n,lambda i:rpc(users[i],'flag',{'id':eid,'mission':26,'answer':answers[i]['flag'],'request':uid()}))
            ranklat,boards=wave(n,lambda i:rpc(users[i],'state',{'id':eid}))
            assert all(len(b['board'])==count and all(t['points']==650 and t['solved']==1 for t in b['board']) for b in boards)
            rpc(host,'end',{'id':eid})
            resource=db.execute("select pg_database_size(current_database()),(select count(*) from pg_stat_activity)").fetchone()
            results.append(dict(teams=count,participants=n,join=join,open=opening,clipboard=copylat,steps=stage_lat,flag=flaglat,ranking_read=ranklat,unexpected_errors=0,db_bytes=resource[0],db_connections_at_end=resource[1]))
            print('ARENA_METRICS',json.dumps(results[-1]),flush=True)
    Path('arena-metrics.json').write_text(json.dumps(results,indent=2))
if __name__=='__main__':main()
