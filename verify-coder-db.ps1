# 验证 Coder 数据库连接脚本
Write-Host "验证 Coder 数据库配置..." -ForegroundColor Green

# 检查 PostgreSQL 状态
Write-Host "`n1. 检查 PostgreSQL 状态:" -ForegroundColor Yellow
kubectl get pods -n coder -l app=postgres

# 检查 Secret
Write-Host "`n2. 检查数据库 Secret:" -ForegroundColor Yellow
kubectl get secret postgres-secret -n coder -o yaml
kubectl get secret coder-db-url -n coder -o yaml

# 检查数据库连接
Write-Host "`n3. 测试数据库连接:" -ForegroundColor Yellow
$PG_POD = kubectl get pods -n coder -l app=postgres -o jsonpath='{.items[0].metadata.name}'
if ($PG_POD) {
    Write-Host "PostgreSQL Pod: $PG_POD"
    kubectl exec -n coder $PG_POD -- psql -U coder -d coder -c "SELECT version();"
} else {
    Write-Host "PostgreSQL Pod 未找到!" -ForegroundColor Red
}

# 检查 Coder Pod 状态
Write-Host "`n4. 检查 Coder Pod 状态:" -ForegroundColor Yellow
kubectl get pods -n coder -l app.kubernetes.io/name=coder

# 检查 Coder Pod 日志
Write-Host "`n5. 检查 Coder Pod 日志 (最近50行):" -ForegroundColor Yellow
$CODER_POD = kubectl get pods -n coder -l app.kubernetes.io/name=coder -o jsonpath='{.items[0].metadata.name}'
if ($CODER_POD) {
    Write-Host "Coder Pod: $CODER_POD"
    kubectl logs -n coder $CODER_POD --tail=50
} else {
    Write-Host "Coder Pod 未找到! 可能还在部署中..." -ForegroundColor Yellow
}

# 检查 Service
Write-Host "`n6. 检查 Service:" -ForegroundColor Yellow
kubectl get svc -n coder

Write-Host "`n验证完成!" -ForegroundColor Green