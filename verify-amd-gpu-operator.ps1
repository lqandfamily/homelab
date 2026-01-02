# AMD GPU Operator 验证脚本

Write-Host "验证AMD GPU Operator安装..." -ForegroundColor Green

# 1. 检查命名空间
Write-Host "`n1. 检查命名空间:" -ForegroundColor Yellow
kubectl get namespace amdgpu-operator

# 2. 检查Helm仓库
Write-Host "`n2. 检查Helm仓库:" -ForegroundColor Yellow
kubectl get helmrepository -n amdgpu-operator

# 3. 检查HelmRelease状态
Write-Host "`n3. 检查HelmRelease状态:" -ForegroundColor Yellow
kubectl get helmrelease -n amdgpu-operator
kubectl describe helmrelease amd-gpu-operator -n amdgpu-operator

# 4. 检查Pod状态
Write-Host "`n4. 检查Pod状态:" -ForegroundColor Yellow
kubectl get pods -n amdgpu-operator

# 5. 检查DeviceConfig
Write-Host "`n5. 检查DeviceConfig:" -ForegroundColor Yellow
kubectl get deviceconfig -n amdgpu-operator
kubectl describe deviceconfig default -n amdgpu-operator

# 6. 检查GPU资源
Write-Host "`n6. 检查GPU资源:" -ForegroundColor Yellow
$nodes = kubectl get nodes -o name
foreach ($node in $nodes) {
    Write-Host "节点: $node" -ForegroundColor Cyan
    kubectl get $node -o json | jq '.status.allocatable | {gpu: .["amd.com/gpu"], memory: .memory, cpu: .cpu}' 2>$null
    if ($LASTEXITCODE -ne 0) {
        kubectl get $node -o jsonpath='{.status.allocatable}'
    }
}

# 6. 检查设备插件
Write-Host "`n6. 检查设备插件:" -ForegroundColor Yellow
kubectl get daemonset -n amdgpu-operator

# 7. 检查GPU节点标签
Write-Host "`n7. 检查GPU节点标签:" -ForegroundColor Yellow
kubectl get nodes --show-labels | grep -i gpu

# 8. 检查KubeVirt GPU支持（如果启用）
Write-Host "`n8. 检查KubeVirt GPU支持:" -ForegroundColor Yellow
if (kubectl get crd | grep -q kubevirt) {
    kubectl get vmgpus -A -o wide 2>$null
    kubectl get hostdevicenames -A -o wide 2>$null
} else {
    Write-Host "KubeVirt未安装，跳过GPU透传检查" -ForegroundColor Gray
}

# 9. 检查日志
Write-Host "`n9. 检查Operator日志:" -ForegroundColor Yellow
$operatorPod = kubectl get pods -n amdgpu-operator -l app.kubernetes.io/name=amd-gpu-operator -o jsonpath='{.items[0].metadata.name}'
if ($operatorPod) {
    Write-Host "Operator Pod: $operatorPod" -ForegroundColor Cyan
    kubectl logs $operatorPod -n amdgpu-operator --tail=50
} else {
    Write-Host "未找到Operator Pod" -ForegroundColor Red
}

# 10. 功能测试
Write-Host "`n10. GPU功能测试:" -ForegroundColor Yellow
Write-Host "创建一个测试Pod来验证GPU访问..." -ForegroundColor Gray

$testPodYaml = @"
apiVersion: v1
kind: Pod
metadata:
  name: gpu-test-pod
  namespace: default
spec:
  containers:
  - name: gpu-test
    image: rocm/rocm-terminal:latest
    command: ["/bin/bash", "-c"]
    args:
      - |
        echo "GPU信息:"
        /opt/rocm/bin/rocm-smi || echo "ROCm SMI不可用"
        echo "设备列表:"
        ls -la /dev/dri/
        sleep 30
    resources:
      limits:
        amd.com/gpu: 1
      requests:
        amd.com/gpu: 1
  restartPolicy: Never
"@

$testPodYaml | kubectl apply -f -

Write-Host "等待测试Pod运行..." -ForegroundColor Gray
Start-Sleep -Seconds 10

kubectl get pod gpu-test-pod
kubectl logs gpu-test-pod

# 清理测试Pod
kubectl delete pod gpu-test-pod --ignore-not-found

Write-Host "`n验证完成!" -ForegroundColor Green