from playwright.sync_api import sync_playwright
from pathlib import Path
import json, shutil, threading
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from functools import partial
server=ThreadingHTTPServer(("127.0.0.1",0),partial(SimpleHTTPRequestHandler,directory="web"))
threading.Thread(target=server.serve_forever,daemon=True).start()
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),args=['--no-sandbox'])
 for w in (360,768,1440):
  page=b.new_page(viewport={'width':w,'height':840})
  page.add_init_script("localStorage.setItem('supabase.auth.token',JSON.stringify({access_token:'fixture'}))")
  stages={1:0,2:0}
  errors=[]
  page.on('pageerror',lambda e:errors.append(str(e)))
  def rpc(route):
   fn=route.request.url.split('/')[-1];a=route.request.post_data_json or {};m=a.get('p_mission',1)
   if fn=='agc_ctf' and a.get('p_action')=='status': d={'available_missions':12,'missions':[{'mission':1,'solved':True},{'mission':2,'solved':False}],'balance':12}
   elif fn=='agc_ctf': d={'mission':m,'mode':m-1,'signal_id':'ea938caa','clue':'R0VORVNJU3thYmNkZWYxMn0='}
   elif fn=='agc_ctf_stage_catalog': d=json.loads(Path('scripts/fixtures/foundation-stage-map.json').read_text())
   elif fn=='agc_ctf_competency_progress': d=[]
   elif fn in ('agc_ctf_foundation','agc_ctf_signal_stage'):
    mission=1 if fn=='agc_ctf_foundation' else 2
    if a['p_action']=='answer': stages[mission]+=1
    d={'stage':stages[mission],'accepted':a['p_action']=='answer','artifact':'6162' if mission==1 else ''}
   elif fn=='agc_ctf_foundation_report': d={'nice':4 if m==1 else 5,'ecsf':2,'hints':1}
   else:d={'points':0}
   route.fulfill(json=d)
  page.route('**/rest/v1/rpc/*',rpc)
  page.goto(f'http://127.0.0.1:{server.server_port}/genesis-cyber-war.html')
  page.locator('#unified-center [data-mode="campaign"]').click()
  for m in (1,2):
   page.wait_for_function("window.genesisProgressSnapshot?.loaded"); page.evaluate('(m)=>window.genesisOpenMission(m)',m)
   tracking=page.locator('#mission-competencies summary')
   tracking.wait_for()
   assert ('6 mapowań' if m==1 else '7 mapowań') in tracking.inner_text()
   tracking.click()
   f=page.locator('.stage-assessment form')
   for step in range(1,6):
    f.locator('input').fill('fixture answer')
    f.locator('button').click()
    page.get_by_text(f'Raport operacyjny · {step}/5').wait_for()
   page.get_by_text('Potwierdzone elementy NICE:',exact=False).wait_for()
   assert page.locator('.competency-tracking p').first.inner_text().startswith('✓')
   assert page.locator('#lab').evaluate('(x)=>x.scrollWidth <= x.clientWidth+1'),(w,m)
   page.locator('#mission-close').click()
  assert not errors,errors
  print(w,'PASS OP001/002')
  page.close()
