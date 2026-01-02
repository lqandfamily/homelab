# AMD GPU Operator 部署脚本
# 适用于Flux和Talos环境

Write-Host "开始部署AMD GPU Operator..." -ForegroundColor Green

# 1. 应用命名空间
Write-Host "创建amdgpu-operator命名空间..." -ForegroundColor Yellow
kubectl apply -f amd-gpu-operator-namespace.yaml

# 2. 应用Helm仓库
Write-Host "添加AMD GPU Operator Helm仓库..." -ForegroundColor Yellow
kubectl apply -f amd-gpu-operator-repository.yaml

# 3. 等待仓库就绪
Write-Host "等待Helm仓库就绪..." -ForegroundColor Yellow
Start-Sleep -Seconds 10

# 4. 应用HelmRelease
Write-Host "部署AMD GPU Operator..." -ForegroundColor Yellow
kubectl apply -f amd-gpu-operator-helm-release.yaml

# 5. 等待Operator就绪
Write-Host "等待AMD GPU Operator控制器就绪..." -ForegroundColor Yellow
Start-Sleep -Seconds 30

# 6. 应用DeviceConfig
Write-Host "应用DeviceConfig配置..." -ForegroundColor Yellow
kubectl apply -f amd-gpu-device-config.yaml

# 5. 等待部署完成
Write-Host "等待AMD GPU Operator部署完成..." -ForegroundColor Yellow
Write-Host "这可能需要几分钟时间..." -ForegroundColor Gray

# 检查部署状态
$maxRetries = 30
$retryCount = 0

while ($retryCount -lt $maxRetries) {
    $status = kubectl get helmrelease amd-gpu-operator -n amdgpu-operator -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}'
    
    if ($status -eq "True") {
        Write-Host "AMD GPU Operator部署成功!" -ForegroundColor Green
        break
    }
    
    Write-Host "等待部署完成... ($($retryCount+1)/$maxRetries)" -ForegroundColor Gray
    Start-Sleep -Seconds 30
    $retryCount++
}

if ($retryCount -eq $maxRetries) {
    Write-Host "部署超时，请检查日志" -ForegroundColor Red
    kubectl get helmrelease amd-gpu-operator -n amdgpu-operator
    kubectl describe helmrelease amd-gpu-operator -n amdgpu-operator
    exit 1
}

# 6. 验证Pod状态
Write-Host "检查Pod状态..." -ForegroundColor Yellow
kubectl get pods -n amdgpu-operator

# 7. 检查GPU设备
Write-Host "检查GPU设备插件..." -ForegroundColor Yellow
kubectl get nodes -o json | jq '.items[].status.allocatable | select(.["amd.com/gpu"] != null)' 

Write-Host "部署完成!" -ForegroundColor Green
Write-Host "请查看 talos-amd-gpu-config.md 文件了解Talos内核配置要求" -ForegroundColor Cyan