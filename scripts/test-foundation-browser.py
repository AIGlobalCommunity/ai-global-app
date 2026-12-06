from playwright.sync_api import sync_playwright
from pathlib import Path
import hashlib, json, shutil, threading, os
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from functools import partial
# Pages overlays this asset directory on web/ during packaging.
art_dir = Path("assets/cyber-war/first-signal")
campaign_art = {art_dir / f"op-{n:03}.webp" for n in range(1, 26)}

class CampaignHandler(SimpleHTTPRequestHandler):
 def translate_path(self, path):
  local = Path(super().translate_path(path))
  asset = local.relative_to(self.directory)
  return str(asset) if asset in campaign_art else str(local)

server=ThreadingHTTPServer(("127.0.0.1",0),partial(CampaignHandler,directory="web"))
threading.Thread(target=server.serve_forever,daemon=True).start()
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),args=['--no-sandbox'])
 widths=tuple(int(x) for x in os.environ.get('GENESIS_TEST_WIDTHS','360,768,1440').split(','))
 for w in widths:
  page=b.new_page(viewport={'width':w,'height':840})
  page.add_init_script("localStorage.setItem('supabase.auth.token',JSON.stringify({access_token:'fixture'}))")
  stages=dict.fromkeys(range(1,97),0)
  cases=json.loads(Path('scripts/fixtures/recovery-cases.json').read_text())
  binary_steps={i:0 for i in range(1,4)}
  binary_wrong=dict.fromkeys(binary_steps,0)
  binary_done=set()
  visible_scores=[False]
  binary_copy=dict.fromkeys(binary_steps,0)
  single_requests=set()
  copy_events=[]
  errors=[]
  attempts=[]
  page.add_init_script("""window.__stageEvents=[];for(const kind of ['pointerdown','click','submit','invalid'])document.addEventListener(kind,e=>{const t=e.target;window.__stageEvents.push({kind,target:t?.tagName,id:t?.id,action:t?.closest?.('.stage-assessment')?t.textContent.slice(0,40):null,valid:t?.validity?.valid});if(window.__stageEvents.length>30)window.__stageEvents.shift()},true)""")
  page.on('pageerror',lambda e:errors.append(str(e)))
  def rpc(route):
   fn=route.request.url.split('/')[-1];a=route.request.post_data_json or {};m=a.get('p_mission',1)
   if fn=='genesis_campaign_copy_attempt':
    copy_events.append(m)
    d=-10
   elif fn=='agc_ctf_career': d={'paths':[]}
   elif fn=='genesis_single_cases':
    d=[{'title':f'BIN-0{i} · Misja {i}','brief':'Materiał testowy','level':i,'artifact':'Pomiar stanowiska','hint':'Sprawdź dane','tool':'Raport','doc':'Odbiór','step':binary_steps[i],'completed':i in binary_done,'missionPoints':(1000 if i in binary_done else 0)-binary_wrong[i]*350-binary_copy[i]} for i in binary_steps]
   elif fn=='genesis_single_mission_board':
    if 'p_visible' in a:visible_scores[0]=a['p_visible']
    d={'visible':visible_scores[0],'missions':{'1':[{'nick':'Gracz fixture','points':650}]}}
   elif fn=='genesis_solo_copy':
    copy_events.append(('bin',m))
    d=0 if binary_copy[m] else -25
    binary_copy[m]-=d
   elif fn=='genesis_single_mission':
    if a.get('p_repeat') and binary_steps[m]==3: binary_steps[m]=0
    was_done=m in binary_done
    req=a.get('p_request')
    replayed=req in single_requests
    accepted=False
    penalty=0
    if a.get('p_step')==binary_steps[m] and req and not replayed:
     single_requests.add(req)
     accepted=a.get('p_choice')==1
     if accepted:
      binary_steps[m]+=1
      if binary_steps[m]==3:binary_done.add(m)
     else:binary_wrong[m]+=1;penalty=350
    d={'step':binary_steps[m],'accepted':accepted,'completed':m in binary_done,'operator':'fixture01',
       'scoreDelta':(1000 if accepted and binary_steps[m]==3 and not was_done else -penalty),
       'replayed':replayed,'penalty':penalty,'wrong':binary_wrong[m],'penaltyTotal':binary_wrong[m]*350,
       'copyPenalty':binary_copy[m],
       'missionPoints':(1000 if m in binary_done else 0)-binary_wrong[m]*350-binary_copy[m]}
    if binary_steps[m]==3:d.update(review='Zweryfikowana decyzja',result='Zaliczone')
    else:d['question']=['Oceń dowód','Pierwsza','Druga','Trzecia']
   elif fn=='agc_ctf_arena_help':
    completed=len(binary_done)
    points=1000*completed-350*sum(binary_wrong.values())-sum(binary_copy.values())
    d=[{'pos':1,'nick':'Fixture','mine':True,'points':points,'solved':completed,'started':len(binary_steps)}] if a.get('p_action')=='ranking' else {'points':points}
   elif fn=='genesis_integrity_operator': d='fixture01'
   elif fn=='genesis_mode_access':
    assert a=={'p_mode':'game'}
    d={'owned':True,'balance':12,'price':1000}
   elif fn=='genesis_single_access':
    assert a=={}
    d={'owned':True,'balance':12,'expires_at':'2099-01-01T00:00:00Z'}
   elif fn=='agc_ctf' and a.get('p_action')=='status': d={'available_missions':96,'missions':[{'mission':n,'solved':True} for n in stages],'balance':12}
   elif fn=='agc_ctf' and m>=13: d={'mission':m,'mode':(m-1)%10,'files':cases[str(m)]['files']}
   elif fn=='agc_ctf': d={'mission':m,'mode':m-1,'signal_id':'ea938caa','case_tag':'cafedead','clue':('GENESIS{123456789a}' if m in (7,8) else 'R0VORVNJU3thYmNkZWYxMn0=')}
   elif fn=='agc_ctf_stage_catalog': d=json.loads(Path('scripts/fixtures/foundation-stage-map.json').read_text())
   elif fn=='agc_ctf_competency_progress': d=[]
   elif fn in ('agc_ctf_foundation','agc_ctf_signal_stage','agc_ctf_operation_stage'):
    mission=m if fn=='agc_ctf_operation_stage' else (1 if fn=='agc_ctf_foundation' else 2)
    if a['p_action']=='answer':
     attempts.append((mission,a.get('p_stage'),stages[mission]))
     if mission>=13:
      expected=cases[str(m)]['answers'][stages[m]]
      if a['p_answer']!=expected:
       print(f'RPC fixture mismatch width={w} OP{mission:03} stage={stages[mission]+1} actual_length={len(a["p_answer"])} expected_length={len(expected)}',flush=True)
       route.fulfill(status=400,json={'message':'Fixture answer mismatch'});return
     stages[mission]+=1
    d={'stage':stages[mission],'accepted':a['p_action']=='answer','artifact':'6162' if mission==1 else ''}
     # The second observation becomes visible only after the first decision.
    if mission in (31,32,33,34,35,36,37,38,39,40,41,42,43) and stages[m]>=1:d['supplement']=cases[str(m)]['supplement']
    if mission>=44 and stages[m]>=1:
     d['stageFiles']={**cases[str(m)]['stage2'],**(cases[str(m)]['stage3'] if stages[m]>=2 else {}),**(cases[str(m)].get('stage4',{}) if stages[m]>=3 else {})}
     d['supplement']='Nowe pliki są dostępne na archive:/evidence.'
    if mission==30 and stages[m]>=2: d['retest']={'sent':100,'received':97,'first_decision':cases['30']['answers'][1].split('|')[-1]}
   elif fn=='agc_ctf_lab':
    if a['p_action']!='state': stages[m]+=1
    records=[{'id':f'SIM-{i}','filename':f'/documents/SIM-{i}.txt','content':'training sample','sha256':hashlib.sha256(b'training sample').hexdigest(),'source':'USER-01','modified_at':'2035-04-22T08:00:00Z'} for i in range({9:24,10:32,11:60,12:20}[m])]
    blocks=[dict(r,data='616263',offset=i*3,sequence=i+1,bytes=3) for i,r in enumerate(records)]
    d={'accepted':True,'stage':stages[m],'case':'deadbeef','documents':records,'blocks':blocks,'stream_bytes':96,'stream_sha256':'b'*64,'flag':'GENESIS{fixture}' if stages[m]==3 else None}
   elif fn=='agc_ctf_foundation_report': d={'nice':4 if m==1 else 5,'ecsf':2,'hints':1}
   else:d={'points':0}
   route.fulfill(json=d)
  page.route('**/rest/v1/rpc/*',rpc)
  page.goto(f'http://127.0.0.1:{server.server_port}/genesis-cyber-war.html')
  landing=page.locator('#unified-center')
  landing.get_by_role('heading',name='Genesis Cyber War 2035').wait_for()
  assert landing.get_by_role('link',name='Zobacz plan certyfikacji',exact=True).get_attribute('href')=='./genesis-certification-paths.html'
  assert landing.get_by_role('link',name='Demo turnieju',exact=False).get_attribute('href')=='./genesis-ctf-arena.html?demo=20'
  assert landing.get_by_role('link',name='Profile certyfikacji',exact=False).get_attribute('href')=='./genesis-certification-paths.html#profile'
  assert landing.get_by_role('link',name='Program szkolenia',exact=False).get_attribute('href')=='./genesis-cyber-curriculum.html'
  page.wait_for_function('document.querySelector(".gcw-hero-art img").naturalWidth>0')
  assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+1')
  landing.get_by_text('Kiedy misja w Multi się blokuje?',exact=True).click()
  landing.get_by_text('Trzeci błąd drużyny w tej misji blokuje ją',exact=False).wait_for()
  if w==360:
   landing.get_by_role('button',name='Multiplayer',exact=False).click()
   page.wait_for_url('**/genesis-ctf-arena.html')
   page.goto(f'http://127.0.0.1:{server.server_port}/genesis-cyber-war.html')
  # Request the exact artwork URLs the cards use and require decodable images.
  if w == 360:
   for art in sorted(campaign_art):
    response = page.request.get(f"http://127.0.0.1:{server.server_port}/{art}")
    assert response.ok and response.body() == art.read_bytes(), art
    assert page.evaluate("""async path => {
      const image = new Image();
      image.src = path;
      await image.decode();
      return image.naturalWidth > 0;
    }""", "/" + art.as_posix()), art
  if w==360:
   landing.get_by_role('link',name='Zobacz plan certyfikacji',exact=True).click()
   page.wait_for_url('**/genesis-certification-paths.html')
   assert page.locator('#profile .gcp-profile').count()==8
   assert page.get_by_text('Zapisy na egzaminy są zamknięte',exact=True).is_visible()
   page.get_by_role('link',name='Monitoring operacyjny',exact=True).click()
   assert page.url.endswith('#soc-noc')
   profile=page.locator('#soc-noc')
   profile.get_by_text('Przykładowe zadania przygotowawcze',exact=True).click()
   profile.get_by_text('OP005',exact=True).wait_for()
   profile.get_by_role('link',name='Zobacz propozycję egzaminu').click()
   assert page.url.endswith('#egzamin-soc-noc')
   section=page.locator('#propozycje-egzaminow')
   assert section.locator('.gcp-proposal').count()==14
   section.get_by_text('Pełny cykl przygotuje Cię do zdania egzaminu.',exact=True).wait_for()
   section.get_by_text('Ukończenie kursu nie będzie warunkiem zapisu.',exact=False).wait_for()
   proposal=section.locator('#egzamin-soc-noc')
   proposal.get_by_role('heading',name='Dyżur i klasyfikacja alarmów').wait_for()
   for label in ('Scenariusz','Co oddajesz','Co ocenimy'):
    proposal.get_by_text(label,exact=True).wait_for()
   assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+1')
   assert not any(word in page.locator('body').inner_text().lower() for word in ('świadczen','rozporządze','równoważn'))
   page.get_by_role('link',name='Mapa certyfikatów',exact=True).click()
   page.wait_for_url('**/genesis-certification-roadmap.html')
   assert page.locator('.matrix .tile').count()==14
   assert page.locator('details[data-reference]').count()==80
   assert page.locator('details[data-reference="Security+"]').count()==1
   assert page.locator('.matrix .tile').get_by_text('200 USD / podejście',exact=False).count()==14
   assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+1')
   page.locator('.tile[href$="#iam"]').click()
   page.wait_for_url('**/genesis-certification-study.html#iam')
   assert page.locator('#iam.study-panel').is_visible()
   assert page.locator('.study-panel:visible').count()==1
   assert page.locator('#iam').get_by_text('ENISA ECSF',exact=False).count()>0
   page.get_by_label('Wybierz certyfikat').select_option('cloud')
   page.wait_for_url('**/genesis-certification-study.html#cloud')
   assert page.locator('#cloud.study-panel').is_visible()
   def locked_cert_progress(route):
    payload=route.request.post_data_json or {}
    if payload.get('p_action')=='status':
     route.fulfill(json={'available_missions':96,'missions':[],'balance':12})
    else:
     route.fallback()
   page.route('**/rest/v1/rpc/agc_ctf',locked_cert_progress)
   page.locator('#cloud').get_by_role('link',name='Przejdź do OP011 w szkoleniu',exact=False).click()
   page.locator('#cert-focus').get_by_text('Zadanie jest zablokowane.',exact=False).wait_for()
   assert page.locator('#cert-focus button').is_hidden()
   page.unroute('**/rest/v1/rpc/agc_ctf',locked_cert_progress)
   page.goto(f'http://127.0.0.1:{server.server_port}/genesis-cyber-war.html')
  page.get_by_role('button',name='Rozpocznij szkolenie',exact=True).click()
  page.locator('#campaign-map').get_by_role('heading',name='Program szkoleniowy',exact=True).wait_for()
  assert page.locator('#campaign-map .chronicle-chapter').count()==24
  assert 'MODUŁ 01' in page.locator('#campaign-map .chronicle-chapter').first.inner_text()
  assert page.locator('#campaign-map .chronicle-chapter').last.get_by_text('Podsumowanie programu').is_visible()
  assert page.evaluate("""async () => {
    const {released}=await (await fetch('./genesis-cyber-curriculum.json')).json();
    return Array.from({length:released},(_,i)=>window.GenesisMissionDifficulty.levelFor(i+1))
      .every(n=>Number.isInteger(n)&&n>=1&&n<=10);
  }""")
  for m in range(1,97):
   print(f'CHECK {w}px OP{m:03}',flush=True)
   page.wait_for_function("window.genesisProgressSnapshot?.loaded")
   if m==26: page.locator(".chronicle-chapter").filter(has_text="Bezpieczeństwo infrastruktury i weryfikacja zmian").click()
   if m==51:
    page.locator(".chronicle-chapter").filter(has_text="Ocena zabezpieczeń i decyzje operacyjne").click()
    covers=page.locator('#campaign-map .chronicle-node img.genesis-op-cover')
    assert covers.count()==17
    assert len(set(covers.evaluate_all('(covers)=>covers.map(img=>img.src)')))==17
    assert len(set(covers.evaluate_all('(covers)=>covers.map(img=>img.dataset.theme)')))==17
   if m==76:
    page.locator('#campaign-map .chronicle-chapter').nth(3).click()
    covers=page.locator('#campaign-map .chronicle-node img.genesis-op-cover')
    assert covers.count()==21
    assert len(set(covers.evaluate_all('(covers)=>covers.map(img=>img.dataset.theme)')))==21
   if m>=13:
    tile=page.locator('#campaign-map .chronicle-node').filter(has_text=f'OP {m:03}')
    level=tile.locator('.mission-difficulty').get_attribute('data-level')
    assert level and 1<=int(level)<=10
    assert f'TRUDNOŚĆ {level}/10' in tile.locator('.mission-difficulty').inner_text()
    assert tile.locator('.chronicle-scale i.lit').count()==int(level)
    tile.click()
    badge=page.locator('#mission-difficulty')
    badge.wait_for(state='visible')
    assert badge.get_attribute('data-level')==level
    assert f'TRUDNOŚĆ {level}/10' in badge.inner_text()
   else: page.evaluate('(m)=>window.genesisOpenMission(m)',m)
   if m==1:
    page.reload()
    page.wait_for_selector('#lab.campaign-fullscreen')
    assert 'operation=1' in page.url
   tracking=page.locator('#mission-competencies .competency-tracking > summary')
   tracking.wait_for()
   visual=page.locator('#genesis-op-visual')
   if 59<=m<=96:
    assert visual.is_visible()
    assert visual.locator('small').inner_text()==f'LABORATORIUM / OP {m:03}'
    assert visual.locator('img').evaluate('(img)=>img.decode().then(()=>img.naturalWidth)')==800
    assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+1')
   else:
    assert visual.count()==0
   if w==360:
    page.locator('#brief').evaluate('''node=>{
      const r=document.createRange(); r.selectNodeContents(node);
      const selection=getSelection();selection.removeAllRanges();selection.addRange(r)
    }''')
    page.keyboard.press('Control+c')
    page.get_by_text('Kopiowanie zablokowane. Zapisano -10 pkt.',exact=False).wait_for()
    assert copy_events[-1]==m
    page.evaluate('getSelection().removeAllRanges()')
   if m>=82:
    assert str({82:11,83:13,84:13,85:11,86:12,87:13,88:12,89:12,90:12,91:12,92:12,93:12,94:12,95:12,96:12}[m])+' mapowań' in tracking.inner_text()
   elif m>=79:
    assert ('7 mapowań' if m==79 else '6 mapowań') in tracking.inner_text()
   elif m>=76:
    assert '13 mapowań' in tracking.inner_text()
   else: assert ('6 mapowań' if m in (1,29,35,41,42,56,57,58,74) else '5 mapowań' if m in (30,31,32,34,36,37,38,39,40,43,46,65,66,67) else '7 mapowań' if m==2 else '4 mapowania') in tracking.inner_text()
   if m==1 and w==360:
    before=len(copy_events)
    field=page.locator('#answer')
    field.fill('własna odpowiedź');field.evaluate('(node)=>node.select()');page.keyboard.press('Control+c')
    assert field.input_value()=='własna odpowiedź'
    page.locator('#output').evaluate('''node=>{
      const r=document.createRange();r.selectNodeContents(node);getSelection().removeAllRanges();getSelection().addRange(r)
    }''')
    page.keyboard.press('Control+c')
    page.evaluate('getSelection().removeAllRanges()')
    field.fill('')
    assert len(copy_events)==before
   tracking.click()
   mappings=json.loads(Path('scripts/fixtures/foundation-stage-map.json').read_text())
   for mapping in mappings:
    if mapping['mission']==m and mapping['framework']=='nice':
     assert mapping['element_id']+' — '+mapping['description'] in page.locator('.competency-tracking').inner_text()
   if m in (15,16,17,18,20,21,22):
    key='/evidence/'+{15:'exceptions.csv',16:'clocks.csv',17:'retention.csv',18:'certificates.csv',20:'heartbeats.csv',21:'grants.csv',22:'replicas.csv'}[m]
    page.get_by_label('Materiał sprawy').select_option(key)
    assert cases[str(m)]['files'][key] in page.locator('.stage-assessment pre').inner_text()

   if m in (37,38):
    simulation=page.get_by_role("button",name="Przetestuj regułę" if m==37 else "Przeprowadź kwalifikację")
    left,right=cases[str(m)]["answers"][0].lower().split("|")
    page.get_by_label("Słowo kluczowe" if m==37 else "Minimum · dowody").select_option(left)
    page.get_by_label("Wyjątek" if m==37 else "Minimum · odtwarzalność").select_option(right)
    simulation.click()
    assert simulation.locator("..").get_by_text("rozbieżność",exact=False).count()==0
    assert simulation.locator("..").get_by_text("· zgodność",exact=False).count()==(5 if m==37 else 4)
   elif m==39:
    first=cases[str(m)]["answers"][0].split("|")[0]
    page.get_by_role("button",name=first+" ·",exact=False).click()
    page.get_by_text("1/4 tyg.",exact=False).wait_for()
    page.get_by_role("button",name="Cofnij moduł").click()
   elif m==40:
    page.get_by_label("Węzeł pomiarowy").select_option("EDGE")
    page.get_by_role("button",name="Wyślij sondę").click()
    page.get_by_text("(rezerwowy):",exact=False).wait_for()
   elif m==41:
    page.get_by_label("Pozycja nagrania").press("End")
    page.get_by_text("Dopasowania BURST: 3").wait_for()
   elif m==42:
    page.get_by_role("button",name="odsłoń",exact=False).first.click()
    page.get_by_role("button",name="TN",exact=True).click()
    page.get_by_text("TN 1",exact=False).wait_for()
   elif m==43:
    page.get_by_role("button",name="Uruchom próbę").click()
    for event,t in json.loads(cases[str(m)]["files"]["/evidence/field.json"])["events"]:
     page.get_by_text(f"{event} · referencja {t} s · pominięty",exact=True).wait_for()
   elif m>=94:
    shell=page.locator('#cmd')
    for command in ('scan','connect archive'):
     shell.fill(command);shell.press('Enter')
    board=page.locator('.observatory');board.wait_for()
    board.get_by_role('button',name='Odczytaj dane w konsoli').click()
    assert shell.input_value()=='cat /evidence/observatory-1.json'
    shell.press('Enter')
    assert json.loads(cases[str(m)]['files']['/evidence/observatory-1.json'])['kind'] in page.locator('#output').inner_text()
   elif m>=91:
    shell=page.locator('#cmd')
    for command in ('scan','connect archive'):
     shell.fill(command);shell.press('Enter')
    board=page.locator('.field-sim');board.wait_for()
    board.get_by_role('button',name='Odczytaj dane w konsoli').click()
    assert shell.input_value()=='cat /evidence/field-1.json'
    shell.press('Enter')
    assert json.loads(cases[str(m)]['files']['/evidence/field-1.json'])['kind'] in page.locator('#output').inner_text()
   elif m>=88:
    shell=page.locator('#cmd')
    for command in ('scan','connect archive'):
     shell.fill(command);shell.press('Enter')
    board=page.locator('.decision-lab')
    board.wait_for()
    board.get_by_role('button',name='Odczytaj dane w konsoli').click()
    assert shell.input_value()=='cat /evidence/decision-1.json'
    shell.press('Enter')
    assert json.loads(cases[str(m)]['files']['/evidence/decision-1.json'])['kind'] in page.locator('#output').inner_text()
   elif m>=79:
    shell=page.locator('#cmd')
    for command in ('scan','connect archive'):
     shell.fill(command);shell.press('Enter')
    page.get_by_role('button',name='Materiał',exact=True).click()
    assert shell.input_value()=='cat /evidence/1-records.txt'
    shell.press('Enter')
    assert cases[str(m)]['files']['/evidence/1-records.txt'].splitlines()[0] in page.locator('#output').inner_text()
    page.get_by_role('heading',name='Cel ćwiczenia',exact=True).wait_for()
    if m>=82:
     page.get_by_role('button',name='Wstaw analizę do konsoli').click()
     assert shell.input_value().split()[0]=={82:'timewindow',83:'seizureboard',84:'fragmentboard',85:'causaltrace',86:'artifactprobe',87:'kitbench'}[m]
     shell.press('Enter')
     assert page.locator('.evidence-command-row').count()==6
     if m==85:
      shell.fill('causaltrace /evidence/1-records.txt PATH START END');shell.press('Enter')
      assert cases[str(m)]['answers'][0] in page.locator('#output').inner_text()
   elif m>=44:
    page.get_by_role('button',name='Przejdź do konsoli').click()
    shell=page.locator('#cmd')
    for command in ('scan','connect archive','ls /evidence'):
     shell.fill(command)
     shell.press('Enter')
    first={44:'baseline.csv',45:'inventory.csv',46:'assets.csv',47:'services.csv',48:'links.csv',49:'calibration.csv',50:'requirements.csv',51:'labeled-events.csv',52:'workstations.csv',53:'auth.csv',54:'ledger.csv',55:'partitions.csv',56:'dependencies.csv',57:'flows.csv',58:'data-inventory.csv',59:'reports.csv',60:'models.csv',61:'windows.csv',62:'claims.csv',63:'bench.csv',64:'performance.csv',65:'offers.csv',66:'impact.csv',67:'events.csv',68:'applications.csv',69:'leases.csv',70:'questions.csv',71:'queue.csv',72:'signals.csv',73:'deliveries.csv',74:'findings.csv',75:'scenarios.csv',76:'intake.csv',77:'mail-exports.csv',78:'imaging.csv'}[m]
    shell.fill('cat /evidence/'+first)
    shell.press('Enter')
    assert cases[str(m)]['files']['/evidence/'+first].split('\n')[0] in page.locator('#output').inner_text()
    if m>=68:
     page.get_by_role('button',name='Wstaw próbę do konsoli').click()
     assert shell.input_value().split()[0]=={68:'waivercheck',69:'leaseview',70:'pairtest',71:'prioritydesk',72:'contextjoin',73:'ledgerstep',74:'patchrank',75:'controlaudit',76:'custodyview',77:'mailview',78:'vaultview'}[m]
    if m==44:
     threshold=cases[str(m)]['files']['/evidence/policy.txt'].split('ANY/')[1].split('.')[0]
     command='sensorcheck /evidence/baseline.csv ANY '+threshold
    elif m==45: command='csvgroup /evidence/inventory.csv control'
    elif m==46: command='csvwhere /evidence/assets.csv critical YES version V1 exposure EXPOSED'
    elif m==47: command='csvwhere /evidence/services.csv priority CRITICAL'
    elif m==48: command='routecheck /evidence/links.csv '+cases[str(m)]['answers'][0].split('|')[0]+' 8'
    elif m==49: command='iqrcheck /evidence/calibration.csv seconds'
    elif m==50: command='csvwhere /evidence/requirements.csv mandatory YES'
    elif m==51:
     zone,severity,threshold=cases[str(m)]['answers'][0].split('|')
     command=f'runrule /evidence/labeled-events.csv ZONE={zone} AND SEVERITY={severity} AND COUNT>={threshold}'
    elif m==52: command='csvwhere /evidence/workstations.csv writeblock YES network ISOLATED tool_verified YES'
    elif m==53: command='correlate /evidence/auth.csv /evidence/proxy.csv /evidence/endpoint.csv'
    elif m==54: command='chaincheck /evidence/ledger.csv'
    elif m==55: command='csvwhere /evidence/partitions.csv type EVIDENCE mode RO'
    elif m==56:
     target=cases[str(m)]['files']['/evidence/supplier.txt'].split('komponentu ')[1].split('.')[0]
     command='depscan /evidence/dependencies.csv /evidence/services.csv '+target
    elif m==57: command='policytest /evidence/current.csv /evidence/flows.csv'
    elif m==58: command='csvwhere /evidence/data-inventory.csv necessary NO'
    elif m==71: command='prioritydesk /evidence/queue.csv /evidence/owners.csv 0'
    elif m==72: command='contextjoin /evidence/signals.csv /evidence/service-windows.csv ALL'
    elif m==73: command='ledgerstep /evidence/deliveries.csv /evidence/journal.csv 5'
    elif m==74: command='patchrank /evidence/assets.csv /evidence/findings.csv'
    elif m==75: command='controlaudit /evidence/scenarios.csv /evidence/observations.csv'
    elif m==76: command='custodyview /evidence/intake.csv authority'
    elif m==77: command='mailview /evidence/mail-exports.csv mailbox'
    elif m==78: command='vaultview /evidence/imaging.csv writeblock'
    elif m==68: command='waivercheck /evidence/applications.csv /evidence/controls.csv'
    elif m==69:
     row=cases[str(m)]['files']['/evidence/leases.csv'].splitlines()[1].split(',')
     command=f'leaseview /evidence/leases.csv {row[1]} {row[2]}'
    elif m==70: command='pairtest /evidence/questions.csv '+' '.join(cases[str(m)]['answers'][0].split('|')[:2])
    elif m==65:
     limit=cases[str(m)]['files']['/evidence/tender.txt'].split('update_hours<=')[1].split(',')[0]
     command='tendercheck /evidence/offers.csv '+limit
    elif m==66: command='biacalc /evidence/impact.csv'
    elif m==67: command='chronicle /evidence/events.csv '+cases[str(m)]['answers'][1].split('|')[0]
    else: command={59:'lineage /evidence/reports.csv /evidence/origins.csv',60:'contrast /evidence/models.csv /evidence/first-shift.csv',61:'incidence /evidence/windows.csv',62:'bulletin /evidence/claims.csv PARTNER 12',63:'benchgap /evidence/bench.csv /evidence/limits.csv',64:'cohortmix /evidence/performance.csv 50'}[m]
    shell.fill(command)
    shell.press('Enter')
    page.locator('.console-telemetry .console-metric').first.wait_for()
    if m>=53: page.get_by_role('heading',name='Cel ćwiczenia',exact=True).wait_for()
    assert page.locator('.console-phase[data-state=active]').count()==1
   elif m>=23:
    work=page.get_by_label({23:'Widok ramki',24:'Wybór progu',25:'Kolejność meldunków',26:'Mapa torów',27:'Próbnik kolejki',28:'Inspektor eksportu',29:'Tabela dowodów',30:'Tabela dowodów',31:'Tabela dowodów',32:'Tabela dowodów',33:'Tabela dowodów',34:'Tabela dowodów',35:'Tabela dowodów',36:'Tabela dowodów'}[m])
    before=work.locator('..').inner_text()
    work.select_option(index=1)
    after=work.locator('..').inner_text()
    assert before!=after,(m,'unchanged workbench')
    assert len(page.locator('#brief').inner_text())>250
   if m in (13,14,19):
    case=cases[str(m)]
    path='/evidence/'+case['answers'][0]+'.txt'
    page.get_by_label('Materiał sprawy').select_option(path)
    page.get_by_role('button',name='Oblicz SHA-256 pliku').click()
    page.get_by_text(case['answers'][1],exact=True).wait_for()
   if m<=8 or m>=13:
    f=page.locator('.stage-assessment form')
    total=5 if m<=2 else 4 if m>=76 else 3
    for step in range(1,total+1):
     if m in (31,32,33,34,35,36,37,38,39,40,41,42,43): assert page.get_by_role('heading',name='Niezależny pomiar kontrolny').is_visible()==(step>=2)
     if m>=94:
      board=page.locator('.observatory');board.wait_for()
      files=cases[str(m)]['files' if step==1 else 'stage'+str(step)]
      data=json.loads(files['/evidence/observatory-'+str(step)+'.json'])
      assert board.get_attribute('data-kind')==data['kind'],(w,m,step)
      assert board.locator('.obs-steps [data-state=done]').count()==step-1
      if data['kind']=='calibrate':
       for i in range(len(data['cards'])):
        board.get_by_role('button',name='Testuj regułę').nth(i).click()
        assert board.locator('svg rect').count()==len(data['samples'])
      elif data['kind']=='scanner':
       for i in range(len(data['cards'])):board.get_by_role('button',name='Skanuj próbkę').nth(i).click()
       assert board.get_by_label('Przebadane próbki').evaluate('n=>n.value')==len(data['cards'])
       assert board.locator('.obs-chip[data-hit=true]').count()==2
      elif data['kind']=='extract':
       answer=cases[str(m)]['answers'][step-1].split('|')
       start,length=int(answer[1]),int(answer[2])
       board.locator('.obs-memory button').nth(start).click()
       board.locator('.obs-memory button').nth(start+length-1).click()
       assert board.locator('.obs-memory button[data-selected=true]').count()==length
      elif data['kind']=='integrity':
       for i,c in enumerate(data['cards']):
        board.get_by_role('button',name='Oblicz SHA-256',exact=True).nth(i).click()
        digest=hashlib.sha256(files[c['path']].encode()).hexdigest()
        board.get_by_text(digest,exact=True).last.wait_for()
      elif data['kind']=='replay':
       board.get_by_role('button',name='Następne zdarzenie').click()
       assert board.locator('.obs-tape .obs-card').count()==1
       board.get_by_label('Pozycja odtwarzania').fill(str(len(data['cards'])))
       assert board.locator('.obs-tape .obs-card').count()==len(data['cards'])
       board.get_by_role('button',name='NETWORK',exact=True).click()
       assert board.locator('.obs-tape .obs-card').count()==len([c for c in data['cards'] if c['channel']!='NETWORK'])
      elif data['kind']=='network':
       board.get_by_role('button',name='Pokaż przepływ').first.click()
       assert board.locator('svg polygon').count()==1
      elif data['kind']=='traffic':
       board.get_by_label('Próbny próg').fill(str(data['threshold']))
       assert board.locator('svg rect[fill="#b45309"]').count()==2
      else:
       board.get_by_role('button',name='Oznacz',exact=True).first.click()
       assert board.locator('[data-selected=true]').count()==1
     elif m>=91:
      board=page.locator('.field-sim');board.wait_for()
      files=cases[str(m)]['files' if step==1 else 'stage'+str(step)]
      data=json.loads(files['/evidence/field-'+str(step)+'.json'])
      assert board.get_attribute('data-kind')==data['kind'],(w,m,step)
      assert board.locator('.field-steps [data-state=done]').count()==step-1
      if data['kind']=='scene':
       board.get_by_role('button',name='Oznacz',exact=True).first.click();assert board.locator('[data-selected=true]').count()==1
       board.get_by_role('button',name='Reset symulacji').click();assert board.locator('[data-selected=true]').count()==0
      elif data['kind'] in ('sequence','custody','report','media'):
       board.get_by_role('button',name='Dodaj do planu').first.click()
       board.get_by_role('button',name='Dodaj do planu').nth(1).click()
       assert board.locator('.field-order-item').count()==2
       board.locator('.field-order-item').nth(1).get_by_role('button',name='↑').click()
       board.locator('.field-order-item').first.get_by_role('button',name='Usuń').click()
       assert board.locator('.field-order-item').count()==1
       if data['kind']=='sequence':board.get_by_role('button',name='Sprawdź zależności planu').click()
       if data['kind']=='custody':board.get_by_role('button',name='Odtwórz przekazania').click()
      elif data['kind']=='volatile':
       board.get_by_role('button',name='Symuluj utratę zasilania').click()
       assert board.get_by_label('Pamięć ulotna').evaluate('n=>n.value')==0
       board.get_by_role('button',name='Przywróć model').click()
       assert board.get_by_label('Pamięć ulotna').evaluate('n=>n.value')==data['volatile']
      elif data['kind']=='triage':
       board.locator('.field-tree').get_by_role('button',name='NIE',exact=True).click()
       assert 'Ścieżka przejścia zakończona' in board.locator('.field-tree').inner_text()
       board.get_by_role('button',name='Rozpocznij drzewo od nowa').click()
       board.locator('.field-tree').get_by_role('button',name='TAK',exact=True).click()
       assert 'Zakres chroniony?' in board.locator('.field-tree').inner_text()
      elif data['kind']=='risk':
       board.get_by_role('button',name='Symuluj kontrolę').first.click()
       assert board.locator('.field-risk-matrix [data-trial=true]').count()==1
      elif data['kind']=='dock':
       answer=cases[str(m)]['answers'][step-1].split('|')
       board.locator('.field-bank').nth(0).locator('button[data-port="'+answer[1]+'"]').click()
       board.locator('.field-bank').nth(1).locator('button[data-port="'+answer[2]+'"]').click()
       board.get_by_role('button',name='RW',exact=True).click();board.get_by_role('button',name='Symuluj połączenie').click()
       assert board.locator('.field-status[data-valid=false]').count()==1
       board.get_by_role('button',name='RO',exact=True).click();board.get_by_role('button',name='Symuluj połączenie').click()
       assert board.locator('.field-status[data-valid=true]').count()==1
      elif data['kind']=='writecheck':
       for i,path in enumerate((data['before'],data['after'])):
        board.get_by_role('button',name='Oblicz SHA-256',exact=True).nth(i).click()
        digest=hashlib.sha256(files[path].encode()).hexdigest()
        board.get_by_text(digest,exact=True).last.wait_for()
      elif data['kind']=='range':
       board.get_by_label('Próbny offset').fill(str(data['offset']))
       board.get_by_label('Próbna długość').fill(str(data['length']))
       assert board.locator('.field-byte[data-selected=true]').count()==data['length']
     elif m>=88:
      board=page.locator('.decision-lab')
      board.wait_for()
      data=json.loads(cases[str(m)]['files' if step==1 else 'stage'+str(step)]['/evidence/decision-'+str(step)+'.json'])
      assert board.get_attribute('data-kind')==data['kind'],(w,m,step)
      assert board.locator('.decision-steps [data-state=done]').count()==step-1
      if data['kind']=='budget':
       choice=board.get_by_role('button',name='Wybierz',exact=True).first
       choice.click();assert board.locator('[data-selected=true]').count()==1
       board.get_by_role('button',name='Wyczyść próbę').click();assert board.locator('[data-selected=true]').count()==0
      elif data['kind']=='bits':
       board.locator('.decision-bitrow button').first.click();assert board.locator('.decision-bitrow button[aria-pressed=true]').count()==1
      elif data['kind']=='partition':
       board.get_by_role('spinbutton').nth(0).fill('16');board.get_by_role('spinbutton').nth(1).fill('10');board.get_by_role('button',name='Symuluj zakres').first.click();assert board.locator('.partition-proposal[data-valid=true]').count()==1
      elif data['kind']=='hypothesis':
       for model in ('REVERSE','XOR'):board.get_by_role('button',name='Uruchom '+model).click()
       assert board.locator('.decision-card .decision-status code').count()==2
      elif data['kind']=='parity':
       board.get_by_label('Hipoteza brakującego bajtu').fill('00');board.get_by_role('button',name='Sprawdź hipotezę parzystości').click();assert 'Parzystość próby' in board.locator('.decision-status').inner_text()
      elif data['kind']=='hash':
       for i,card in enumerate(data['cards']):
        board.get_by_role('button',name='Oblicz SHA-256',exact=True).nth(i).click()
        digest=hashlib.sha256(cases[str(m)]['stage'+str(step)][card['path']].encode()).hexdigest()
        board.get_by_text(digest,exact=True).last.wait_for()
      elif data['kind']=='schedule':
       starts=cases[str(m)]['answers'][step-1].split('|')[1:4]
       for i,card in enumerate(data['cards']):
        slider=board.get_by_label('Start '+card['name'])
        slider.fill(starts[i])
       assert board.locator('.decision-status[data-valid=true]').count()==1
      elif data['kind'] in ('disclosure','ack'):
       board.get_by_role('button',name='Wybierz',exact=True).first.click();assert board.locator('[data-selected=true]').count()==1
     elif m>=44:
      assert page.locator('.console-phase[data-state=done]').count()==step-1
      if step>=2:
       if m>=82:
        shell=page.locator('#cmd')
        page.get_by_role('button',name='Wstaw analizę do konsoli').click()
        assert shell.input_value().endswith('/'+str(step)+'-records.txt')
        shell.press('Enter')
        assert page.locator('.evidence-command-row').count()==6
        if m==86 and step==2:
         ident=cases[str(m)]['answers'][1].split('|')[0]
         shell.fill('artifactprobe /evidence/2-records.txt HEADER '+ident);shell.press('Enter')
         assert cases[str(m)]['answers'][1].split('|')[-1] in page.locator('#output').inner_text()
        if m==87 and step==2:
         records=cases[str(m)]['stage2']['/evidence/2-records.txt'].splitlines()[1:]
         for record in records:
          row=record.split(' | ')
          if row[3]=='0'*64:
           shell.fill('sha256sum '+row[1]);shell.press('Enter')
         for digest in cases[str(m)]['answers'][1].split('|')[1::2]:
          page.locator('#output').get_by_text(digest,exact=False).wait_for()
        if m==87 and step==3:
         shell.fill('kitbench /evidence/3-records.txt PLAN');shell.press('Enter')
         assert cases[str(m)]['answers'][2] in page.locator('#output').inner_text()
        if m==84 and step==2:
         records=cases[str(m)]['stage2']['/evidence/2-records.txt'].splitlines()[1:]
         approved=sorted((r.split(' | ') for r in records if r.split(' | ')[3]=='YES'),key=lambda r:int(r[1]))
         shell.fill('joinfiles '+' '.join('/evidence/'+r[4] for r in approved));shell.press('Enter')
         assert cases[str(m)]['answers'][1].split('|')[-1] in page.locator('#output').inner_text()
        if m==84 and step==3:
         records=cases[str(m)]['stage3']['/evidence/3-records.txt'].splitlines()[1:]
         artifact=next(r.split(' | ')[1] for r in records if r.split(' | ')[3]=='0'*64)
         shell.fill('sha256sum '+artifact);shell.press('Enter')
         page.locator('#output').get_by_text(cases[str(m)]['answers'][2].split('|')[-1],exact=False).wait_for()
       key=next(iter(cases[str(m)]['stage'+str(step)]))
       shell=page.locator('#cmd')
       shell.fill('cat '+key)
       shell.press('Enter')
       assert cases[str(m)]['stage'+str(step)][key].split('\n')[0] in page.locator('#output').inner_text()
       if 76<=m<=78:
        if step==(2 if m==78 else 3):
         manifest=cases[str(m)]['stage'+str(step)][key]
         artifact=next(row.split(',')[1] for row in manifest.splitlines()[1:] if row.split(',')[2]=='0'*64)
         shell.fill('sha256sum '+artifact)
         shell.press('Enter')
         page.locator('#output').get_by_text(cases[str(m)]['answers'][step-1].split('|')[-1],exact=False).wait_for()
        command={76:'custodyview',77:'mailview',78:'vaultview'}[m]+' '+key+' id'
        shell.fill(command)
        shell.press('Enter')
        page.locator('.console-telemetry .console-metric').first.wait_for()
       if m in (74,75):
        target=cases[str(m)]['answers'][0].split('|')[0]
        if m==74: command='patchplan /evidence/patch-options.csv '+target+' 40' if step==2 else 'csvwhere /evidence/receipts.csv signature DRAFT'
        else: command='auditvoices /evidence/'+('samples.csv' if step==2 else 'retest.csv')+' '+target
        shell.fill(command)
        shell.press('Enter')
        page.locator('.console-telemetry .console-metric').first.wait_for()
       if 47<=m<=49:
        command=({47:'alloccheck /evidence/relays.csv '+' '.join(cases[str(m)]['answers'][1].split('|')[:3]),48:'routecheck /evidence/links-retest.csv '+cases[str(m)]['answers'][1].split('|')[0]+' 8',49:'csvwhere /evidence/attempts.csv outcome FAIL'} if step==2 else {47:'comparecsv /evidence/failover.csv demand served',48:'csvgroup /evidence/samples.csv status',49:'iqrcheck /evidence/transfer.csv seconds'})[m]
        shell.fill(command)
        shell.press('Enter')
        assert page.locator('.console-telemetry .console-metric').count()>0
       if 50<=m<=52:
        if m==50:
         command='testplan /evidence/test-catalog.csv '+' '.join(cases[str(m)]['answers'][1].split('|')[:4]) if step==2 else 'csvgroup /evidence/observations.csv observed'
        elif m==51:
         zone,severity,threshold=cases[str(m)]['answers'][0].split('|')
         path='live-events.csv' if step==2 else 'blind-events.csv'
         command=f'runrule /evidence/{path} ZONE={zone} AND SEVERITY={severity} AND COUNT>={threshold}'
        else:
         command='digestmatch '+' '.join(sorted(k for k in cases[str(m)]['stage2'] if k.endswith('.img'))) if step==2 else 'csvgroup /evidence/transfers.csv receipt'
        shell.fill(command)
        shell.press('Enter')
        page.locator('.console-telemetry .console-metric').first.wait_for()
        if m==52 and step==2: page.get_by_text('UNIKALNE SKRÓTY=',exact=False).wait_for()
       if 53<=m<=55:
        if m==53: command='csvwhere /evidence/exports.csv outcome COMPLETE' if step==2 else 'csvgroup /evidence/containment.csv result'
        elif m==54: command='chaincheck /evidence/'+cases[str(m)]['answers'][1].split('|')[0] if step==2 else 'csvgroup /evidence/independent.csv status'
        elif step==2: command='vmount '+cases[str(m)]['answers'][0].split('|')[0]
        else: command='csvgroup /evidence/reports.csv receipt'
        shell.fill(command)
        shell.press('Enter')
        page.locator('.console-telemetry .console-metric').first.wait_for()
        if m==55 and step==2:
         record=cases[str(m)]['answers'][1].split('|')[0]
         row=next(r.split(',') for r in cases[str(m)]['stage2']['/evidence/index.csv'].splitlines()[1:] if r.split(',')[0]==record)
         shell.fill('vhash '+row[1]+' '+row[2])
         shell.press('Enter')
         page.get_by_text('SHA256='+cases[str(m)]['answers'][1].split('|')[1],exact=False).wait_for()
       if 56<=m<=58:
        if m==56: command='csvwhere /evidence/controls.csv verified YES' if step==2 else 'csvgroup /evidence/supplier-retest.csv result'
        elif m==57: command='policytest /evidence/'+cases[str(m)]['answers'][1].split('|')[0]+' /evidence/'+('flows.csv' if step==2 else 'blind-flows.csv')
        else: command='riskcalc /evidence/treatments.csv' if step==2 else 'csvgroup /evidence/privacy-retest.csv retention_ok'
        shell.fill(command)
        shell.press('Enter')
        page.locator('.console-telemetry .console-metric').first.wait_for()
       if 65<=m<=67:
        if m==65: command='covercheck /evidence/controls.csv '+' '.join(cases[str(m)]['answers'][1].split('|')[:-1]) if step==2 else 'csvgroup /evidence/receipts.csv result'
        elif m==66: command='criticalpath /evidence/jobs.csv' if step==2 else 'recoverycheck /evidence/recovery.csv '+' '.join(cases[str(m)]['answers'][0].split('|'))
        else: command='scopecheck /evidence/scope.csv '+cases[str(m)]['answers'][1].split('|')[0]+(' /evidence/corrections.csv' if step==3 else '')
        shell.fill(command)
        shell.press('Enter')
        page.locator('.console-telemetry .console-metric').first.wait_for()
     if m==30:
      observation=page.get_by_role('heading',name='Pomiar kontrolny po decyzji')
      assert observation.is_visible()==(step==3)
     if m in (39,40,41,42,43):
      board=page.locator('.field-decision')
      for token in cases[str(m)]['answers'][step-1].split('|'):board.get_by_role('button',name=token,exact=True).click()
      board.get_by_role('button',name='Zatwierdź decyzję').click()
     else:
      previous=f'Raport operacyjny · {step-1}/{total}'
      page.get_by_role('heading',name=previous,exact=True).wait_for()
      field=f.locator('input')
      answer=cases[str(m)]['answers'][step-1] if m>=13 else 'fixture answer'
      field.fill(answer)
      assert field.input_value()==answer,(w,m,step,'answer truncated')
      # Keep the real pointer interaction; centre the control away from the sticky header.
      button=f.locator('button')
      button.evaluate("node=>node.scrollIntoView({block:'center',inline:'nearest',behavior:'instant'})")
      if m==86 and step==2:
       field.press('Enter')
      else:
       button.click()
     try:
      page.get_by_role('heading',name=f'Raport operacyjny · {step}/{total}',exact=True).wait_for()
      assert stages[m]==step,(w,m,step,stages[m])
      assert not page.locator('.stage-assessment [role=alert]').count()
     except Exception:
      print(f'FAILED width={w} OP{m:03} step={step}/{total} fixture_stage={stages[m]} recent_rpc={attempts[-5:]} errors={errors[-5:]}',flush=True)
      print(page.locator('#mission-competencies .stage-assessment').all_inner_texts()[-1][:1000],flush=True)
      print('BROWSER EVENTS',page.evaluate('window.__stageEvents'),flush=True)
      print('FORM DIAGNOSTICS',page.evaluate("""()=>{const f=document.querySelector('.stage-assessment form'),b=f?.querySelector('button'),i=f?.querySelector('input'),r=b?.getBoundingClientRect();return {valid:f?.checkValidity(),length:i?.value.length,disabled:b?.disabled,active:document.activeElement?.outerHTML.slice(0,200),hit:r?document.elementFromPoint(r.x+r.width/2,r.y+r.height/2)?.outerHTML.slice(0,250):null,rect:r?.toJSON(),scroll:document.querySelector('#lab')?.scrollTop}}"""),flush=True)
      raise
    page.get_by_text('Potwierdzone elementy NICE:',exact=False).wait_for()
   else:
    lab=page.locator('#op0910')
    for step in range(1,4):
     lab.locator('textarea').fill('fixture answer')
     lab.get_by_role('button',name='Sprawdź etap',exact=False).click()
     lab.get_by_text(f'Postęp laboratorium: {step}/3',exact=True).wait_for()
    page.get_by_text('Raport zatwierdzony · NICE',exact=False).wait_for()
   assert page.locator('.competency-tracking p').first.inner_text().startswith('✓')
   assert page.locator('#lab').evaluate('(x)=>x.scrollWidth <= x.clientWidth+1'),(w,m)
   page.locator('#mission-close').click()
  home=f'http://127.0.0.1:{server.server_port}/genesis-cyber-war.html'
  for m in range(1,4):
   page.goto(home)
   page.locator('#unified-center [data-mode="arena"]').click()
   card=page.locator(f'[data-binary-labs] [data-case="{m}"]')
   card.get_by_text('Twój wynik: 0 pkt netto',exact=True).wait_for()
   if m==1:
    share=page.get_by_role('checkbox',name='Pokazuj moje wyniki poszczególnych misji innym graczom Single')
    card.get_by_text('Gracz fixture · +650 pkt',exact=True).wait_for()
    share.check()
    page.get_by_text('Udostępnianie włączone.',exact=False).wait_for()
    share.uncheck()
    page.get_by_text('Udostępnianie wyłączone.',exact=False).wait_for()
   card.click()
   lab=page.locator('.binary-dialog:visible')
   lab.get_by_text('Operator fixture01',exact=False).wait_for()
   assert not page.get_by_role('button',name='Trening Single',exact=True).count()
   assert not page.get_by_role('button',name='Egzamin Single',exact=False).count()
   score=page.locator('#progress-dashboard .progress-metrics > div').filter(has_text='Punkty').locator('strong')
   if m==1:
    score.get_by_text('0',exact=True).wait_for()
    lab.get_by_role('button',name='Zamknij laboratorium').focus()
    lab.locator('pre').first.evaluate("(e)=>{const r=document.createRange();r.selectNodeContents(e);const s=getSelection();s.removeAllRanges();s.addRange(r)}")
    page.keyboard.press('Control+c')
    copy_card=page.locator('.genesis-answer-feedback[data-verdict="wrong"][data-impact="loss"]')
    copy_card.get_by_text('Kopiowanie zablokowane',exact=True).wait_for()
    copy_card.get_by_text('−25 pkt',exact=True).wait_for()
    score.get_by_text('-25',exact=True).wait_for()
    lab.get_by_text('kary za kopiowanie: 25 pkt',exact=False).wait_for()
    assert copy_events[-1]==('bin',m)
    page.evaluate('getSelection().removeAllRanges()')
    for wrong in range(1,5):
     lab.get_by_label('Pierwsza',exact=True).check()
     lab.get_by_role('button',name='Sprawdź decyzję').click()
     loss=page.locator('.genesis-answer-feedback[data-verdict="wrong"][data-impact="loss"]')
     loss.locator('.genesis-feedback-points').get_by_text('−350 pkt',exact=True).wait_for()
     loss.get_by_text('Błędna odpowiedź',exact=True).wait_for()
     loss.get_by_text('Kara za błędną odpowiedź: 35% wartości misji.',exact=True).wait_for()
     assert loss.locator('.genesis-feedback-points').evaluate('(e)=>getComputedStyle(e).color')=='rgb(255, 175, 183)'
     page.get_by_role('button',name='Zamknij komunikat o wyniku').click()
     lab.get_by_text(f'Wynik misji: {-350*wrong-25} pkt',exact=False).wait_for()
     score.get_by_text(str(-350*wrong-25),exact=True).wait_for()
    page.locator('#solo-ranking').get_by_text('-1425 pkt',exact=False).wait_for()
   for _ in range(3):
    route=lab.get_by_role('region',name='Etapy misji')
    assert route.locator('[aria-current="step"]').inner_text().startswith(f'{_+1}.')
    assert route.locator('[data-step-state="done"]').count()==_
    lab.get_by_label('Druga',exact=True).check()
    lab.get_by_role('button',name='Sprawdź decyzję').click()
    page.wait_for_function('(step)=>document.querySelector(".binary-dialog:not([hidden])").textContent.includes("ukończone etapy "+step+"/3")',arg=_+1)
    banner=page.locator('.genesis-answer-feedback[data-verdict="correct"]')
    expected='+1000 pkt' if _==2 else '0 pkt'
    assert expected.replace(' ','')==''.join(banner.locator('.genesis-feedback-points').inner_text().split())
    assert banner.get_attribute('data-impact')==('gain' if _==2 else 'none')
    banner.get_by_text('Punkty za ukończenie misji.' if _==2 else 'Etap zaliczony. Punkty otrzymasz po ukończeniu misji.',exact=True).wait_for()
    if _==2: assert banner.locator('.genesis-feedback-points').evaluate('(e)=>getComputedStyle(e).color')=='rgb(145, 255, 199)'
    banner.get_by_role('button',name='Zamknij komunikat o wyniku').click()
   lab.get_by_text('Zweryfikowana decyzja').wait_for()
   score.get_by_text(str(1000*m-1425),exact=True).wait_for()
   page.wait_for_function(
    '([id,impact,points])=>{const card=[...document.querySelectorAll("[data-case]")].find(e=>e.dataset.case===String(id));const badge=card?.querySelector(".solo-mission-points");return badge?.dataset.impact===impact&&badge.textContent.includes(points)}',
    arg=[m,'loss' if m==1 else 'gain','425' if m==1 else '1000'])
   assert lab.get_by_role('region',name='Etapy misji').locator('[data-step-state="done"]').count()==3
   if m==1:
    page.locator('#solo-ranking summary').click()
    assert not page.locator('#solo-ranking').get_attribute('open')
    lab.get_by_role('button',name='Powtórz laboratorium').click()
    for replay_step in range(3):
     lab.get_by_label('Druga',exact=True).check()
     lab.get_by_role('button',name='Sprawdź decyzję').click()
     lab.get_by_text(f'ukończone etapy {replay_step+1}/3',exact=False).wait_for()
    lab.get_by_text('Zweryfikowana decyzja',exact=True).wait_for()
    score.get_by_text('-425',exact=True).wait_for()
    page.reload()
    page.locator('#progress-dashboard .progress-metrics > div').filter(has_text='Punkty').get_by_text('-425',exact=True).wait_for()
  page.evaluate("genesisAnswerFeedback({scoreDelta:0,attemptsRemaining:0,burned:true},false,'multi-flag')")
  burn=page.locator('.genesis-answer-feedback[data-verdict="wrong"][data-impact="none"]')
  burn.get_by_text('Błędna flaga',exact=True).wait_for()
  burn.get_by_text('Trzeci błąd. Misja spalona, zdobyte punkty zostają.',exact=True).wait_for()
  burn.get_by_text('Pozostałe próby drużyny: 0/3',exact=True).wait_for()
  assert burn.evaluate('(e)=>e.getBoundingClientRect().width <= innerWidth')
  page.evaluate("genesisAnswerFeedback({scoreDelta:-60,trainingPrompt:'Sprawdź zakres danych'},false,'campaign-stage')")
  direction=page.locator('.genesis-answer-feedback[data-verdict="wrong"]')
  direction.get_by_text('−60 pkt',exact=True).wait_for()
  direction.get_by_text('Co sprawdzić: Zakres i reguły.',exact=False).wait_for()
  direction.get_by_role('button',name='Zamknij komunikat o wyniku').click()
  page.evaluate("genesisAnswerFeedback({scoreDelta:250},true,'campaign-stage')")
  bonus=page.locator('.genesis-answer-feedback[data-verdict="correct"][data-impact="gain"]')
  bonus.get_by_text('+250 pkt',exact=True).wait_for()
  bonus.get_by_text('Punkty za zaliczenie etapu.',exact=True).wait_for()
  bonus.get_by_role('button',name='Zamknij komunikat o wyniku').click()
  if w==1440:
   stage_rows=json.loads(Path('scripts/fixtures/foundation-stage-map.json').read_text())
   nice=json.loads(Path('web/genesis-nice-official.json').read_text())
   ecsf=json.loads(Path('web/genesis-ecsf-official.json').read_text())
   roles={e['element_identifier']:set() for e in nice['elements'] if e['element_type']=='work_role'}
   for r in nice['relationships']:
    if r['source_element_identifier'] in roles: roles[r['source_element_identifier']].add(r['dest_element_identifier'])
   profiles={r['id']:{k+':'+v for k in ('tasks','skills','knowledge') for v in r[k]} for r in ecsf['roles']}
   for framework,mode,config in [('nice','competencies-tab',roles),('ecsf','enisa-tab',profiles)]:
    tested=set()
    for role,keys in config.items():
     ids={r['mission'] for r in stage_rows if r['framework']==framework and r['element_id'] in keys}-tested
     if not ids:continue
     page.goto(home)
     page.locator(f'#unified-center [data-mode="{mode}"]').click()
     page.locator('#role-picker select').select_option(role)
     page.get_by_role('button',name='ROZPOCZNIJ SZKOLENIE W TEJ ROLI').click()
     for m in sorted(ids):
      chapter=1+(m-1)//25
      page.locator('#career-training .chronicle-chapter').filter(has_text=f'MODUŁ {chapter:02}').click()
      tile=page.locator('#career-training .chronicle-node').filter(has_text=f'OP {m:03}')
      assert tile.locator('.mission-difficulty').get_attribute('data-level')==str(page.evaluate('(m)=>GenesisMissionDifficulty.levelFor(m)',m))
      tile.click()
      page.locator('#lab [data-copy-allowed] small').filter(has_text=f'OP{m} ·').wait_for()
      page.locator('#mission-close').click()
      tested.add(m)
    assert tested==set(range(1,97)),(framework,tested)
  page.goto(f'http://127.0.0.1:{server.server_port}/genesis-cyber-curriculum.html#katalog')
  page.get_by_role('heading',name='Katalog 600 zadań praktycznych i mapa kompetencji').wait_for()
  page.get_by_text('Widoczne zadania: 600 / 600').wait_for()
  assert page.locator('#list .module-card').count()==24
  assert page.locator('#coverage .coverage-track').count()==12
  assert page.locator('#list .task-state[data-state="live"]').count()==96
  assert page.locator('#list .task-state[data-state="planned"]').count()==504
  assert page.evaluate('document.documentElement.scrollWidth<=innerWidth+1')
  assert page.locator('#chapter option').count()==25
  assert page.get_by_role('heading',name='Moduł 03 · Ocena zabezpieczeń i decyzje operacyjne',exact=True).is_visible()
  assert page.locator('tbody tr').count()==600
  assert page.locator('#coverage article').count()==6
  assert page.locator('#coverage div').filter(has_text='100%').count()==6
  page.locator('#state').select_option('Planowana')
  assert page.locator('tbody tr').count()==504
  page.locator('#search').fill('OP600')
  assert page.locator('tbody tr').count()==1
  page.get_by_text('Plan oceny etapów',exact=True).click()
  assert '3. Odbiór zadania' in page.locator('details[open]').inner_text()
  assert page.locator('#list .task-code').inner_text()=='OP600'
  assert page.locator('#list .cell-label:visible').count()==(2 if w==360 else 0)
  if w==360:
   with page.expect_download() as downloaded:
    page.locator('#download').click()
   csv=Path(downloaded.value.path()).read_text(encoding='utf-8-sig')
   assert 'OP600' in csv and 'OP599' not in csv
  assert page.evaluate('document.documentElement.scrollWidth<=innerWidth+1')
  assert not errors,errors
  print(w,'PASS OP001–OP096')
  page.close()
