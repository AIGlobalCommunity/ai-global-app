/* Read-only instruments for the full training console. All sources are case files. */
(() => {
  const csv = (read, path, header) => {
    const [columns, ...lines] = read(path).trim().split(/\r?\n/);
    if (columns !== header) throw Error('Sprawdź kolejność plików i nazwy kolumn: ' + header);
    return lines.map(line => line.split(','));
  };
  const tools = {
    lineage(read, args) {
      const reports = csv(read,args[0],'report,sector,origin,verified,age_h');
      const origins = new Map(csv(read,args[1],'origin,lineage'));
      const bySector = new Map();
      for (const [,sector,source,verified,age] of reports) {
        if (verified !== 'YES' || Number(age)>24) continue;
        if (!bySector.has(sector)) bySector.set(sector,new Set());
        if (!origins.has(source)) throw Error('Brak źródła w rejestrze: '+source);
        bySector.get(sector).add(origins.get(source));
      }
      return [...bySector].map(([sector,families])=>[sector,families.size,[...families].join(', ')]);
    },
    contrast(read,args) {
      const models = csv(read,args[0],'hypothesis,signal,expected');
      const observed = csv(read,args[1],'signal,observed,quality').filter(row=>row[2]==='SIGNED');
      const results = new Map();
      for (const [model,signal,value] of models) {
        if (!results.has(model)) results.set(model,[]);
        if (observed.some(row=>row[0]===signal && row[1]!==value)) results.get(model).push(signal);
      }
      return [...results].map(([model,conflicts])=>[model,conflicts.length,conflicts.join(', ') || 'brak sprzeczności']);
    },
    incidence(read,args) {
      const rows = csv(read,args[0],'sector,window,alerts,requests,quality');
      const totals = new Map();
      for (const [sector,window,alerts,requests,quality] of rows) {
        if (quality !== 'VALID') continue;
        const key=sector+' / '+window;
        const sum=totals.get(key)||[0,0];
        sum[0]+=Number(alerts);
        sum[1]+=Number(requests);
        totals.set(key,sum);
      }
      return [...totals].map(([key,[alerts,requests]])=>[key,1000*alerts/requests,alerts+' alarmów / '+requests+' żądań']);
    }
  };
  const config = {
    lineage:[59,2,'Niezależne rodziny źródeł'],
    contrast:[60,2,'Sprzeczności z podpisanym pomiarem'],
    incidence:[61,1,'Alarmy na tysiąc żądań']
  };
  window.genesisIntelCommand = (command,mission,args,read,out) => {
    const [required,count,label]=config[command];
    if (mission!==required || args.length!==count) throw Error('Sprawdź składnię w instrukcji stanowiska OP'+required);
    const rows=tools[command](read,args);
    out(label+'\n'+rows.map(row=>row.join(' | ')).join('\n'));
    document.dispatchEvent(new CustomEvent('genesis:console-lab',{detail:{mission,label,metrics:rows.map(([name,value])=>[name,value]),intelRows:rows}}));
  };
})();
