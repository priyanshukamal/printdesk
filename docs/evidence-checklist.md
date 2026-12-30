# Evidence checklist (save files in docs/evidence/)

| ID | Evidence | Rubric category | Done |
|---|---|---|---|
| SS-1 | 7 tests pass, tool versions | Local application | [ ] |
| SS-2 | Local registration and duplicate rejection | Local application | [ ] |
| SS-3 | Completion, persistence, health/version | Local application | [ ] |
| SS-4 | Reviewed Terraform plan | Azure IaC | [ ] |
| SS-5 | Second plan: no changes | Azure IaC | [ ] |
| SS-6 | Portal resources and tags | Azure IaC | [ ] |
| SS-7 | NSG, identity, cost estimate | IaC / security | [ ] |
| SS-8 | Second Ansible run | Host configuration | [ ] |
| SS-9 | Services, loopback sockets, versions | Host configuration | [ ] |
| SS-10 | Secrets/variables names, branch protection | V1 / security | [ ] |
| SS-11 | PR checks and review | V1 | [ ] |
| SS-12 | V1 run, run ID, artifact ID | V1 | [ ] |
| SS-13 | Blob objects, checksum, VM verification | V1 | [ ] |
| SS-14 | V1 app via tunnel | V1 / host | [ ] |
| SS-15 | Dashboard, V1 annotation, platform metrics | SRE | [ ] |
| SS-16 | Alert pending and firing | SRE / resilience | [ ] |
| SS-17 | Alert resolved, incident log | SRE / resilience | [ ] |
| SS-18 | Failed V2 CI, merge blocked | V2 | [ ] |
| SS-19 | V2 run, app, retained records, dashboard | V2 | [ ] |
| SS-20 | Failed release rolled back | Resilience | [ ] |

## Release record
| Release | Run ID | Artifact ID | Commit SHA | ZIP SHA256 | Deployed UTC |
|---|---|---|---|---|---|
| V1 | | | | | |
| V2 | | | | | |

## Incident timeline (UTC)
| Event | Time | Evidence |
|---|---|---|
| Outage introduced | | incident.log |
| Detected (alert firing) | | |
| Mitigated (nginx started) | | |
| Recovered (alert resolved) | | |

Time to detect: ____  Time to recover: ____  Root cause: ____
Logs and metrics used: ____

## SLO report
Window: ____  Samples: ____  Failed: ____  SLI: ____%  Budget used: ____%

## Before / after V2 (30 min each)
| Window | Availability | p95 ms | CPU % | Memory % |
|---|---|---|---|---|
| Before | | | | |
| After | | | | |

## Cost
Estimate (with calculator link or export): ____  Approved by: ____  Teardown date: ____

## Recommendation
Ready / not ready for training deployment: ____
Unresolved risks and remediation: ____ (e.g. single VM, co-located monitoring, no TLS)

## AI assistance statement
AI was used to draft infrastructure, pipeline, monitoring and V2 code.
Human validation performed by: ____  What was checked or changed: ____

## Team contributions
| Member | Contribution | Can demonstrate |
|---|---|---|
| | | |
