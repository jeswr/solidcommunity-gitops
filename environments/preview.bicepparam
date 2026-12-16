using '../infra/main.bicep'

// Preview for the SolidOS team on ODI's Azure, ahead of the full migration. Same image and config
// shape as test: pods under paths, no migrated accounts. Lives in the same resource group as
// production, with its own plan, storage and network.
param env = 'preview'
param planSku = 'B1'
// CSS main plus the fork fixes (#132, #135, #136, #138-#140): upstream main alone crashes about hourly.
// Built by the image workflow from this branch (with the redesign merged in) with
// css_repo=https://github.com/jeswr/CommunitySolidServer.git, css_ref=ca52454c297e54ecbf4ab83ebdae6ef4335c8512.
param image = 'odisolidcommunity.azurecr.io/solidcommunity-gitops:redesign-4e4e6c25d'
param pullIdentityName = 'sc-runtime'
param cssConfig = 'config/test.json'
param extraArgs = '--loggingLevel info'
param maxOldSpaceMb = 1280
param storageSku = 'Premium_LRS'
param shareQuotaGb = 100
// Fresh root whenever the landing page or the base URL changes (v5: moved from
// solidos.solid-experiments.org to solidos.demo.theodi.org). The landing page
// (templates/root/wac/index.html) is only written when the root is created, and account data
// holds absolute pod and WebID URLs for the old base URL. Earlier roots (v1-v4) stay in the share.
param dataSubPath = 'v5'

// Served at solidos.demo.theodi.org (theodi.org zone on Cloudflare, managed by ODI). The records
// must exist before deploying, and be DNS only (grey cloud), or the managed certificate can't be
// issued or renewed (Cloudflare's free edge certificate wouldn't cover a second-level name anyway):
//   CNAME solidos.demo        -> sc-preview-a34dqfq3bqsng.azurewebsites.net
//   TXT   asuid.solidos.demo  =  the customDomainVerificationId deployment output
// Earlier host: solidos.solid-experiments.org (its binding stays on the site until removed).
param baseUrl = 'https://solidos.demo.theodi.org/'
param managedCertHostName = 'solidos.demo.theodi.org'
