# Aplica o SQL de RLS no Postgres remoto do Supabase (projeto linkado).
#
# Uma vez na máquina:
#   npx supabase login
#   npx supabase link --project-ref bwdyzdhguwknbcagdado
#   (senha em: Supabase Dashboard → Project Settings → Database)
#
# Sempre que quiser reaplicar:
#   .\scripts\aplicar_rls_custos_excel_remoto.ps1
#   ou: npm run db:apply-rls-custos-excel

$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $PSScriptRoot)

Write-Host "Aplicando supabase/RELATORIO_CUSTOS_EXCEL_SNAPSHOT_RLS_EMAIL.sql ..." -ForegroundColor Cyan
npx supabase db query -f supabase/RELATORIO_CUSTOS_EXCEL_SNAPSHOT_RLS_EMAIL.sql --linked --agent=no
if ($LASTEXITCODE -ne 0) {
  Write-Host ""
  Write-Host "Dica: rode 'npx supabase login' e 'npx supabase link --project-ref bwdyzdhguwknbcagdado' se ainda não fez." -ForegroundColor Yellow
  exit $LASTEXITCODE
}
Write-Host "Concluído." -ForegroundColor Green
