(()=>{
'use strict';
let mission=0, activity=null, pending=Promise.resolve(), lastInput=0;
const record=(entry,event)=>{pending=pending.then(()=>window.genesisPaidAccess.rpc('genesis_training_quality_activity',{p_mission:entry.mission,p_tab:entry.id,p_event:event})).catch(()=>{});return pending;};
const close=()=>{if(activity){const previous=activity;activity=null;record(previous,'pause');}};
function start(){
 if(!mission||activity||document.hidden||!document.hasFocus()||!globalThis.crypto?.randomUUID)return;
 activity={mission,id:crypto.randomUUID()};
 record(activity,'open');
}
function interaction(){lastInput=performance.now();start();}
document.addEventListener('genesis:mission',event=>{
 close();mission=event.detail.arena?0:Number(event.detail.mission)||0;interaction();
});
document.addEventListener('genesis:mission-closed',()=>{mission=0;close();});
for(const event of ['pointerdown','keydown','scroll'])document.addEventListener(event,interaction,{capture:true,passive:true});
document.addEventListener('visibilitychange',()=>document.hidden?close():interaction());
window.addEventListener('focus',interaction);
window.addEventListener('blur',close);
window.addEventListener('pagehide',close);
setInterval(()=>{
 if(!activity)return;
 if(document.hidden||!document.hasFocus()||performance.now()-lastInput>90000){close();return;}
 record(activity,'sample');
},20000);
window.genesisTrainingSample=()=>activity?record(activity,'sample'):Promise.resolve();
window.genesisTrainingQualityDone=id=>{
 if(Number(id)!==mission)return;activity=null;mission=0;
};

const categories=[
 [/sha|hash|skrót|odcisk|integralno|sum.*kontrol/i,'Integralność materiału','Wróć do dowodu i sprawdź, z którego pliku lub pola liczysz skrót i co dokładnie porównujesz.'],
 [/termin|okno|stref|kolejno|czas|chronolog|harmonogram/i,'Czas i kolejność','Wróć do osi zdarzeń. Sprawdź wspólną jednostkę, moment odniesienia i czy granica z odprawy jest włączona.'],
 [/próg|limit|koszt|budżet|procent|współczyn|mianown|ile |oblicz/i,'Obliczenia i zakres','Wróć do danych wejściowych. Sprawdź, które rekordy wolno liczyć, ich jednostki oraz moment zaokrąglenia.'],
 [/wyjątek|uprawn|odbiorc|zakres|polityk|profil|mandat/i,'Zakres i reguły','Wróć do reguł z odprawy. Sprawdź podmiot, środowisko i warunki, które muszą być spełnione jednocześnie.'],
 [/decyzj|wniosek|zalec|werdykt|meldun|uzasadn|eskal|oceń/i,'Wniosek i dowód','Wróć do materiałów. Spróbuj wskazać konkretny dowód wspierający wniosek oraz fakt, który mógłby go podważyć.'],
 [/źródł|identyfik|id |rejestr|rekord|plik|log/i,'Wybór źródła','Wróć do indeksu materiałów. Sprawdź identyfikator, rewizję i status rekordu przed połączeniem danych.'],
];
const defaults={
 1:['Kodowanie materiału','Wróć do próbki. Najpierw rozdziel zapis od treści, a potem sprawdź długość i format wyniku.'],
 2:['Przekształcenia sygnału','Wróć do aktualnej warstwy sygnału. Sprawdź, czy przetwarzasz oryginał, czy wynik poprzedniego etapu.'],
 9:['Źródła i wiarygodność','Wróć do archiwum sprawy. Porównaj autorstwo wpisu z niezależnym zapisem przed oparciem na nim wniosku.'],
 10:['Składanie materiału','Wróć do metadanych fragmentów. Sprawdź kolejność i kompletność przed obliczeniem skrótu.'],
 11:['Materiały dochodzenia','Wróć do rejestru źródeł. Oddziel obserwację z zapisu od interpretacji w raporcie.'],
 12:['Uzasadnienie reakcji','Wróć do osi incydentu i kryteriów reakcji. Sprawdź, czy decyzja opiera się na potwierdzonym dowodzie.'],
};
window.genesisTrainingDirection=(reply,context)=>{
 if(context==='campaign-flag')return ['Flaga końcowa','Wróć do ostatniego zaliczonego etapu albo materiału końcowego. Sprawdź, czy flaga pochodzi z bieżącego zadania i ma pełny format.'];
 if(context!=='campaign-stage')return null;
 const prompt=typeof reply.trainingPrompt==='string'?reply.trainingPrompt:'';
 for(const [key,title,advice] of categories)if(key.test(prompt))return [title,advice];
 return defaults[mission]||['Odprawa i materiały etapu','Wróć do polecenia. Sprawdź, który dowód uzasadnia odpowiedź, które dane wchodzą w zakres i czy wynik ma wymagany format.'];
};
})();
