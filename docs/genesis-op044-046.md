# OP044–OP046: Console-driven labs

Three campaign missions with individually seeded synthetic evidence. The target is approximately 30 minutes per average learner, pending timed learner testing; not a forced delay. All three use the existing virtual GENESIS Shell and have three graded server stages, four existing hint levels, score ledger, competency passport and the shared integrity module. No live systems are accessed.

| Mission | Workflow | Console tools |
|---|---|---|
| OP044 Sensor Academy | Baseline detection metrics → compare four rules → independent blind trial | scan, connect, ls, cat, sensorcheck |
| OP045 Hardening Grid | Audit 24 controls and exceptions → select three non-reboot packages → independent service checks | cat, csvwhere, csvgroup, csvsum |
| OP046 Shield Rollout | Filter asset scope → dependency-ordered change → uncertainty budget and access verification | csvwhere, csvgroup, csvsum |

Initial evidence is on archive:/evidence. The assessment RPC returns additional evidence only after the prior stage is accepted; it does not return the private expected report. Reload restores the same variant. The console is a browser-based simulation, not a real OS shell. Console tools are allowed for accessibility and education; staged evidence is not a guarantee of immunity to AI or inspection of client traffic.

Server test: supabase/tests/genesis_operations_044_046.sql (rollback). Browser checks cover PC/tablet/mobile, console output, competency view and mission stages using synthetic fixtures. Planned coverage remains 600 missions; displaced unassessed elements are preserved in the future curriculum instead of being marked assessed.
