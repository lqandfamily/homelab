# Coder 部署脚本
# 确保在 homelab 目录下运行此脚本

Write-Host "开始部署 Coder..." -ForegroundColor Green

# 1. 创建命名空间
Write-Host "1. 创建 Coder 命名空间..." -ForegroundColor Yellow
kubectl apply -f coder-namespace.yaml

# 2. 部署 PostgreSQL
Write-Host "2. 部署 PostgreSQL..." -ForegroundColor Yellow
kubectl apply -f postgres-deployment.yaml

# 确保数据库 Secret 已创建
Write-Host "确保数据库连接 Secret 已创建..." -ForegroundColor Yellow
kubectl get secret coder-db-url -n coder

# 等待 PostgreSQL 启动
Write-Host "等待 PostgreSQL 启动..." -ForegroundColor Yellow
kubectl wait --for=condition=ready pod -l app=postgres -n coder --timeout=300s

# 验证数据库连接
Write-Host "验证数据库连接..." -ForegroundColor Yellow
$PG_POD = kubectl get pods -n coder -l app=postgres -o jsonpath='{.items[0].metadata.name}'
if ($PG_POD) {
    kubectl exec -n coder $PG_POD -- psql -U coder -d coder -c "SELECT 'Database connection successful';"
}

# 检查 Secret 是否已创建
Write-Host "检查数据库连接 Secret..." -ForegroundColor Yellow
$secretExists = kubectl get secret coder-db-url -n coder -o name 2>$null
if (-not $secretExists) {
    Write-Host "创建数据库连接 Secret..." -ForegroundColor Yellow
    kubectl apply -f postgres-deployment.yaml
}

# 3. 添加 Helm Repository
Write-Host "3. 添加 Coder Helm 仓库..." -ForegroundColor Yellow
kubectl apply -f coder-repository.yaml

# 等待 HelmRepository 就绪
Write-Host "等待 HelmRepository 就绪..." -ForegroundColor Yellow
kubectl wait --for=condition=ready helmrepository coder -n coder --timeout=60s

# 4. 部署 Coder
Write-Host "4. 部署 Coder..." -ForegroundColor Yellow
kubectl apply -f coder-helm-release.yaml

# 5. 创建 HTTPRoute
Write-Host "5. 创建 HTTPRoute..." -ForegroundColor Yellow
kubectl apply -f coder-http-route.yaml

Write-Host "部署完成！等待所有组件就绪..." -ForegroundColor Green

# 等待 Coder 部署完成
Write-Host "等待 Coder 部署完成..." -ForegroundColor Yellow
kubectl wait --for=condition=ready helmrelease coder -n coder --timeout=600s

# 检查部署状态
Write-Host "检查 Coder 部署状态..." -ForegroundColor Yellow
$helmRelease = kubectl get helmrelease coder -n coder -o json 2>$null
if ($helmRelease) {
    $status = ($helmRelease | ConvertFrom-Json).status.conditions[-1].message
    Write-Host "Helm Release 状态: $status" -ForegroundColor Green
}

# 显示部署状态
Write-Host "部署状态：" -ForegroundColor Green
kubectl get all -n coder

# 显示访问信息
Write-Host "访问信息：" -ForegroundColor Green
Write-Host "Coder 将可以通过 https://coder.lqandfamily.xyz 访问"
Write-Host "请确保 DNS 已正确配置指向你的集群"

# 如果需要查看日志
Write-Host "如需查看 Coder 日志，请运行：" -ForegroundColor Yellow
Write-Host "kubectl logs -n coder -l app.kubernetes.io/name=coder"