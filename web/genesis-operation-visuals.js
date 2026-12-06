(() => {
  'use strict';
  const dot = (x,y,r=8) => '<circle cx="'+x+'" cy="'+y+'" r="'+r+'" class="glow"/>';
  const ring = (x,y,r) => '<circle cx="'+x+'" cy="'+y+'" r="'+r+'" class="line"/>';
  const box = (x,y,w,h,r=10,cls='shade') => '<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+r+'" class="'+cls+'"/>';
  const path = (d,cls='line') => '<path d="'+d+'" class="'+cls+'"/>';
  const repeat = (n,fn) => Array.from({length:n},(_,i)=>fn(i)).join('');
  const paper = (x,y,angle=0) => '<g transform="translate('+x+' '+y+') rotate('+angle+')">'+box(-80,-106,160,212,12)+path('M-53 -49H24 M-53 -17H53 M-53 13H45 M-53 43H21','dim')+'</g>';
  const sweep = (x,y) => ring(x,y,122)+ring(x,y,87)+ring(x,y,52)+path('M'+(x-142)+' '+y+'h284m-142 -143v286','dim');
  // Editorial illustration only. Shapes never represent puzzle inputs or answers.
  const editions = {
    59: ['Pulpit dyżurnego','#ffba70','#4e2937','echo-desk',()=>paper(326,200,-16)+paper(489,200,13)+path('M231 211H312l16 -30 18 59 23 -78 19 49H577','beam')+dot(577,211)],
    60: ['Komora hipotez','#cfabff','#342356','hypothesis-room',()=>ring(400,200,117)+ring(400,200,90)+path('M136 104C252 103 262 187 400 200S552 292 664 296 M136 296C252 297 262 213 400 200S552 108 664 104','beam')+dot(136,104)+dot(136,296)+dot(664,104)+dot(664,296)+box(376,180,48,40,5,'glow')],
    61: ['Radar obserwacji','#61f4e3','#073c4a','quiet-watch',()=>sweep(400,200)+path('M400 200L448 87A123 123 0 0 1 526 200Z','shade')+path('M400 200L448 87','beam')+dot(452,164)+dot(337,246)+dot(422,263)+repeat(4,i=>path('M'+(142+i*18)+' 305v-'+(24+i*12),'dim'))],
    62: ['Biuro depesz','#91caff','#133a65','dispatch-window',()=>box(220,104,338,198,14)+path('M220 119l169 117 169 -117 M220 301l133 -89m205 89L425 212','line')+path('M515 283q97 9 111 -70m-31 16 31 -16 3 35','beam')+repeat(3,i=>path('M'+(122+i*13)+' '+(140+i*46)+'h84','dim'))],
    63: ['Hala odbioru','#9bf5a5','#17493b','acceptance-bay',()=>repeat(3,i=>box(202+i*132,87,132,215,8,i===1?'shade':'line'))+path('M171 315H629m-370 24h282 M466 264l28 28 68 -77','beam')+box(352,120,96,124,8,'dim')+repeat(3,i=>dot(235+i*132,112,5))],
    64: ['Tablica porównań','#f2a6ff','#43234d','denominator-shift',()=>path('M170 300h460m-460 0V104 M399 86v235','dim')+repeat(8,i=>box(195+i*52,295-[80,141,108,155,130,176,154,109][i],30,[80,141,108,155,130,176,154,109][i],4,i>3?'glow':'shade'))+path('M187 235Q382 200 622 159','beam')],
    65: ['Stół kwalifikacji ofert','#ffe17f','#493b16','tender-fortress',()=>paper(314,192,-12)+paper(442,195,8)+path('M515 179l74 -25 74 25v44q0 70 -74 97 -74 -27 -74 -97Z','shade')+path('M551 230l25 25 52 -59','beam')+repeat(3,i=>dot(146,150+i*51,6))],
    66: ['Zegar ciągłości działania','#73cfff','#153054','recovery-clock',()=>ring(283,197,111)+ring(283,197,88)+repeat(12,i=>'<g transform="rotate('+(i*30)+' 283 197)">'+path('M283 93v12','line')+'</g>')+path('M283 139v58l42 35','beam')+dot(283,197)+path('M398 197h64v-60h70v105h79v-53h66','line')+dot(532,137)+dot(611,242)],
    67: ['Kronika incydentu','#ff98be','#542338','incident-chronicle',()=>path('M164 208H640 M539 208q0 -53 49 -62h54','beam')+repeat(5,i=>dot(196+i*92,208,i===3?14:7))+repeat(4,i=>box(167+i*92,i%2?247:105,70,57,7))+path('M196 163v34m92 22v28m92 -84v34m92 27v23','dim')],
    68: ['Punkt autoryzacji','#ffa5a1','#532a34','qualification-gate',()=>path('M251 323V153l149 -71 149 71v170M286 323V177l114 -53 114 53v146','line')+box(324,168,152,127,10)+path('M350 254c16 -56 32 19 58 -19s27 7 47 -9','beam')+path('M341 268h113','dim')+dot(400,150,5)],
    69: ['Granica ważności','#71e4ff','#103c50','lease-boundary',()=>box(282,105,234,190,20,'shade')+path('M330 87v226m140 -226v226 M157 201h26l14 -28 15 56 15 -28h65m215 0h46l14 -28 15 56 15 -28h50','beam')+path('M400 146v55l31 33','line')+ring(400,201,60)+dot(400,201)],
    70: ['Rada pytań','#d0b1ff','#392052','question-budget',()=>ring(398,199,69)+path('M378 179c4 -27 52 -33 57 -4 5 25 -34 26 -34 53','beam')+dot(401,243,5)+path('M332 199H236l-40 -58m40 58 -40 58m268 -58h95l42 -58m-42 58 42 58','line')+dot(196,141)+dot(196,257)+dot(601,141)+dot(601,257)],
    71: ['Sala odpraw','#ffce7e','#51301b','decision-window',()=>path('M230 110H568L485 290H313Z','shade')+path('M213 111H585 M271 201h256 M298 264h204','dim')+path('M400 131V269m0 0 -19 -20m19 20 19 -20','beam')+ring(400,177,28)+dot(400,177)+box(316,301,168,22,10,'line')],
    72: ['Łączność terenowa','#7cf2b9','#123f3c','field-context',()=>repeat(7,i=>path('M127 '+(130+i*24)+'q87 -'+(48+i*4)+' 163 0t146 0 113 -23 124 12','dim'))+path('M190 271l108 -36 38 22 107 -87 69 25 86 -71','beam')+dot(190,271)+dot(443,170)+ring(598,124,31)+dot(598,124)],
    76: ['Łańcuch odpowiedzialności','#f5ba66','#483126','custody-tribunal',()=>repeat(5,i=>paper(150+i*125,195,i%2?7:-7))+path('M100 340H700 M100 340v-20 M700 340v-20','beam')],
    77: ['Poczta i korelacja','#5de1d6','#183d41','mail-evidence',()=>repeat(6,i=>box(110+i%3*200,75+Math.floor(i/3)*130,170,100,8,i===4?'glow':'shade')+path('M'+(110+i%3*200)+' '+(75+Math.floor(i/3)*130)+'l85 53 85 -53','line'))+path('M100 200H700','beam')],
    79: ['Stół rekonstrukcji','#ffbd62','#483019','mirror-bench',()=>repeat(3,i=>box(154+i*155,112,132,165,10,i===1?'glow':'shade')+repeat(4,j=>box(172+i*155,136+j*27,95,13,3,'line')))],
    80: ['Zegary sensorów','#65dfed','#193c54','clock-drift',()=>repeat(3,i=>ring(208+i*182,192,70)+path('M'+(208+i*182)+' 138v54l'+(24-i*18)+' 30','beam'))],
    85: ['Graf przyczynowy','#f472b6','#4c203b','causal-verdict',()=>repeat(4,i=>ring(160+i*160,200,45)+dot(160+i*160,200,12))+path('M205 200H275 M365 200H435 M525 200H595 M160 155Q400 28 640 155 M320 245Q480 340 640 245','beam')+box(304,85,192,42,8,'shade')],
    86: ['Kompas artefaktów','#34d399','#123f35','artifact-compass',()=>repeat(3,i=>box(130+i*185,86,170,215,12)+repeat(6,j=>box(147+i*185,111+j*26,136,18,3,j===i+1?'glow':'shade')))+path('M130 320H670','beam')],
    88: ['Kartografia dowodów','#22d3ee','#103d4e','evidence-cartographer',()=>repeat(8,i=>box(130+(i%4)*140,90+Math.floor(i/4)*110,126,98,8,i===2||i===5?'glow':'shade'))+path('M130 322H676','beam')+repeat(5,i=>path('M'+(130+i*132)+' 312v20','dim'))],
    89: ['Laboratorium hipotez','#e879f9','#472348','hypothesis-lab',()=>box(105,86,266,242,14)+box(429,86,266,242,14)+repeat(4,i=>box(128+i*56,144,46,48,4,i===1?'glow':'shade')+box(452+i*56,144,46,48,4,i===2?'glow':'shade'))+path('M238 235Q400 352 562 235 M238 115Q400 35 562 115','beam')+ring(400,202,39)],
    91: ['Plan miejsca zdarzenia','#38bdf8','#153b59','scene-sentinel',()=>box(105,79,590,250,10)+path('M105 202H695 M300 79V329 M497 79V329','line')+repeat(6,i=>box(136+i%3*195,102+Math.floor(i/3)*125,136,82,8,i===0||i===4?'glow':'shade')+dot(204+i%3*195,143+Math.floor(i/3)*125,12))+path('M105 202H300 M497 202H695','beam')],
    92: ['Komora kwalifikacji','#f472b6','#4c203c','escalation-chamber',()=>box(310,73,180,52,10,'glow')+path('M400 125V149H234V170 M400 149H566V170 M234 222V250H142V272 M234 250H326V272 M566 222V250H474V272 M566 250H658V272','beam')+box(164,170,140,52,7,'shade')+box(496,170,140,52,7,'shade')+repeat(4,i=>box(88+i*172,272,108,48,6,i===2?'glow':'shade'))],
    94: ['Kuźnia sygnatur','#22d3ee','#103d4e','signature-foundry',()=>repeat(6,i=>box(119+i%3*190,88+Math.floor(i/3)*116,170,102,8,i===1||i===4?'glow':'shade')+repeat(3,j=>path('M'+(139+i%3*190)+' '+(117+Math.floor(i/3)*116+j*19)+'h108','dim')))+path('M120 328H680','beam')],
    95: ['Obserwatorium zachowań','#c084fc','#40265a','behavior-observatory',()=>path('M105 201H695','beam')+repeat(8,i=>ring(116+i*80,201,23)+dot(116+i*80,201,5)+box(88+i*80,i%2?247:110,56,35,6,i===4?'glow':'shade')+path('M'+(116+i*80)+' '+(i%2?224:145)+'v'+(i%2?23:33),'dim'))],
    96: ['Trybunał pakietów','#fbbf24','#49351c','packet-tribunal',()=>repeat(3,i=>box(96,81+i*91,130,62,7,'shade'))+box(335,100,130,62,7,'shade')+box(574,201,130,62,7,'glow')+path('M226 112L335 131 M226 203L574 232 M226 294L335 131 M465 131L574 232','beam')+dot(400,131)+dot(639,232)],
    93: ['Stacja obrazowania','#4ade80','#1b4736','imaging-dock',()=>box(118,87,206,226,14,'shade')+box(476,87,206,226,14,'shade')+repeat(3,i=>box(149,116+i*58,144,42,6,i===1?'glow':'dim')+box(507,116+i*58,144,42,6,i===2?'glow':'dim'))+path('M324 200H476','beam')+ring(400,200,43)+path('M380 200l14 14 29 -31','line')],
    90: ['Centrum uzgodnień','#fbbf24','#4b3617','joint-accord',()=>repeat(3,i=>box(120,94+i*80,560,66,8)+repeat(9,j=>box(218+j*47,106+i*80,43,42,3,j>=i*2&&j<i*2+3?'glow':'dim')))+path('M360 75V330','beam')],
    87: ['Przenośny zestaw śledczy','#f59e0b','#48321c','field-toolkit',()=>box(138,89,524,238,16)+box(325,55,150,34,10,'line')+repeat(6,i=>box(158+i%3*166,110+Math.floor(i/3)*98,150,84,6,i===4?'glow':'shade')+path('M'+(180+i%3*166)+' '+(150+Math.floor(i/3)*98)+'h100','dim'))],
    82: ['Oś niepewności','#38bdf8','#15314c','temporal-nexus',()=>path('M130 320H680 M130 320V80','dim')+repeat(6,i=>box(152+[0,30,190,205,340,420][i],84+i*35,[30,60,130,110,48,42][i],18,8,i===2||i===3?'glow':'shade'))+path('M345 145V260 M450 145V260','beam')],
    83: ['Strefa zabezpieczenia','#fbbf24','#49351a','seizure-command',()=>box(125,75,550,255,16)+repeat(6,i=>box(145+(i%3)*172,97+Math.floor(i/3)*112,150,87,8,i===4?'glow':'line')+path('M'+(163+(i%3)*172)+' '+(140+Math.floor(i/3)*112)+'h114','dim'))+path('M400 75V330','beam')],
    84: ['Rekonstrukcja fragmentów','#a78bfa','#38275a','evidence-assembly',()=>repeat(6,i=>box(110+(i%3)*195,78+Math.floor(i/3)*100,165,65,8,i===5?'dim':'shade'))+path('M193 143v35h389v-35 M193 243v26h389v-26 M388 269v30','beam')+box(180,301,410,28,5,'glow')],
    81: ['Mapa pozyskania','#dc99ff','#422647','sector-atlas',()=>repeat(32,i=>box(130+(i%8)*68,78+Math.floor(i/8)*61,52,48,4,i%7===3?'glow':'shade'))],
    78: ['Sejf kopii dowodowych','#b59bff','#34284d','preservation-vault',()=>repeat(5,i=>box(160+i*120,80,100,210,10,i===2?'glow':'shade')+repeat(5,j=>box(172+i*120,100+j*34,76,20,3,'line')))+ring(400,200,112)+path('M150 325H650','beam')],
    74: ['Okno napraw','#ffb35b','#4c3021','patch-triage',()=>repeat(6,i=>box(150+i%3*170,65+Math.floor(i/3)*130,145,100,10,i===2?'glow':'shade')+repeat(3,j=>path('M'+(166+i%3*170)+' '+(88+Math.floor(i/3)*130+j*17)+'h'+(40+j*23),'dim')))+path('M150 340H650 M150 340v-18 M650 340v-18','beam')],
    75: ['Niezależny audyt','#52d5fa','#17374b','control-confidence',()=>sweep(400,200)+repeat(8,i=>{const x=400+Math.cos(i*Math.PI/4)*205,y=200+Math.sin(i*Math.PI/4)*135;return path('M400 200L'+x+' '+y,'dim')+box(x-36,y-25,72,50,6,i%3===0?'glow':'shade')})+dot(400,200,30)],
    73: ['Ślad rewizji','#c3bcff','#26264b','ledger-replay',()=>repeat(5,i=>box(217+i*74,149,58,98,8,i===2?'glow':'shade'))+path('M207 197H171M630 197h-60 M586 145Q568 82 436 82H321q-86 0 -112 39m0 0 44 -12m-44 12 14 -40 M213 255Q242 315 363 315h116q73 0 101 -39m0 0 -42 12m42 -12 -15 41','beam')]
  };
  const memo = new Map();
  function get(mission) {
    const n = Number(mission), edition = editions[n];
    if (!edition) return null;
    if (memo.has(n)) return memo.get(n);
    const [label, ink, halo, theme, scene] = edition;
    const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="400" viewBox="0 0 800 400">'+
      '<defs><linearGradient id="g" x2="100%" y2="100%"><stop stop-color="#08111f"/><stop offset="1" stop-color="'+halo+'"/></linearGradient><radialGradient id="h"><stop stop-color="'+ink+'" stop-opacity=".2"/><stop offset="1" stop-color="'+ink+'" stop-opacity="0"/></radialGradient><pattern id="grid" width="22" height="22" patternUnits="userSpaceOnUse"><circle cx="2" cy="2" r="1" fill="'+ink+'" opacity=".22"/></pattern></defs>'+
      '<style>.line,.dim,.beam,.shade{stroke:'+ink+';stroke-linecap:round;stroke-linejoin:round}.line,.dim,.beam{fill:none}.line{stroke-width:3}.dim{opacity:.42;stroke-width:2}.beam{stroke-width:5}.shade{fill:'+halo+';stroke-width:2.5}.glow{fill:'+ink+'}</style>'+
      '<rect width="800" height="400" fill="url(#g)"/><rect width="800" height="400" fill="url(#grid)" opacity=".6"/><ellipse cx="424" cy="205" rx="342" ry="176" fill="url(#h)"/>'+
      '<path d="M37 85V37H86M714 37h49v48M37 315v48h49M714 363h49v-48" class="dim"/>'+scene()+'</svg>';
    const value = Object.freeze({label,ink,theme,src:'data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg)});
    memo.set(n,value);
    return value;
  }
  function cover(mission) {
    const art = get(mission);
    if (!art) return null;
    const image = document.createElement('img');
    image.className = 'chronicle-art genesis-op-cover';
    image.alt = '';
    image.loading = 'lazy';
    image.decoding = 'async';
    image.width = 800;
    image.height = 400;
    image.dataset.theme = art.theme;
    image.src = art.src;
    return image;
  }
  function clear() { document.getElementById('genesis-op-visual')?.remove(); }
  document.addEventListener('genesis:mission', ({detail}) => {
    clear();
    const art = !detail?.arena && get(detail?.mission);
    const heading = document.querySelector('#lab .lab-heading');
    if (!art || !heading) return;
    const visual = document.createElement('div');
    visual.id = 'genesis-op-visual';
    visual.dataset.theme = art.theme;
    visual.style.setProperty('--op-ink',art.ink);
    visual.setAttribute('aria-hidden','true');
    const picture = cover(detail.mission);
    picture.loading = 'eager';
    const caption = document.createElement('div');
    const label = document.createElement('small');
    label.textContent = 'LABORATORIUM / OP '+String(detail.mission).padStart(3,'0');
    const title = document.createElement('strong');
    title.textContent = art.label;
    caption.append(label,title);
    visual.append(picture,caption);
    heading.after(visual);
  });
  document.addEventListener('genesis:mission-closed',clear);
  window.GenesisOperationVisuals = Object.freeze({cover});
})();
