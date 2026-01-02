# Talos AMD GPU Operator 内核配置指南

## 概述
为了在Talos Linux上成功运行AMD GPU Operator，需要配置特定的内核参数和模块。

 $env:TALOSCONFIG = "C:\Users\blue\Downloads\_out\talosconfig"
ghcr.io/siderolabs/installer:v1.11.5

.\talosctl.exe -n 10.0.0.162 upgrade --image=ghcr.io/siderolabs/installer:v1.11.5

## 必需的Talos配置

### 1. 内核参数
在Talos中，内核参数通过安装配置中的`extraKernelArgs`来设置：

```yaml
machine:
  install:
    extraKernelArgs:
      - amd_iommu=on
      - iommu=on
```

### 2. 系统配置
确保加载以下系统配置：

```yaml
machine:
  sysctls:
    # 启用IOMMU
    vm.nr_hugepages: 1024
    
  features:
    # 启用必要的内核功能
    kubePrism:
      enabled: true
```

### 3. PCI设备配置
禁用AMDGPU驱动（相当于`echo "blacklist nvidia" >> /etc/modprobe.d/blacklist.conf`）：

```yaml
machine:
  files:
    - content: |
        blacklist amdgpu
      permissions: 0o644
      path: /etc/modprobe.d/blacklist.conf
      op: create
```

### 4. 内核模块配置
加载VFIO相关模块：

```yaml
machine:
  kernel:
    modules:
      - name: vfio
      - name: vfio_iommu_type1
      - name: vfio_pci
      # 注意：vfio_virqfd 在Talos Linux v1.11.5中可能不存在
      # 如果遇到模块加载错误，移除此模块
```

### 5. 设备插件权限
确保容器运行时能够访问GPU设备：

```yaml
machine:
  kubelet:
    extraMounts:
      - destination: /dev/vfio
        type: bind
        source: /dev/vfio
        options: [bind, rw]
      - destination: /dev/dri
        type: bind
        source: /dev/dri
        options: [bind, rw]
```

## 验证步骤

### 1. 检查内核参数
```bash
# 检查所有内核参数
talosctl read /proc/cmdline

# 检查IOMMU相关参数
talosctl read /proc/cmdline | grep -E "amd_iommu|iommu"

# 检查AMDGPU黑名单是否生效
talosctl read /proc/cmdline | grep -E "modprobe|blacklist"
```

### 2. 检查模块加载
```bash
talosctl ls /sys/module | grep -E "vfio|amdgpu"
```

### 3. 检查PCI设备
```bash
talosctl read /proc/cmdline
talosctl lspci -nn | grep -i amd
```

## 应用配置

使用talosctl命令直接应用配置：

```bash
# 应用AMD GPU配置
talosctl -n 10.0.0.162 patch machineconfig --patch @- <<EOF
machine:
  install:
    extraKernelArgs:
      - amd_iommu=on
      - iommu=on
  kernel:
    modules:
      - name: vfio
      - name: vfio_iommu_type1
      - name: vfio_pci
      # 注意：vfio_virqfd 在Talos Linux v1.11.5中可能不存在
  files:
    - content: |
        blacklist amdgpu
        install amdgpu /bin/false
      permissions: 0o644
      path: /etc/modprobe.d/blacklist.conf
      op: create
  sysctls:
    vm.nr_hugepages: "1024"
EOF

# 重启节点生效
talosctl reboot -n 10.0.0.162
```

## 故障排除

### 常见问题

1. **IOMMU未启用**
   - 确保在BIOS中启用了SVM和IOMMU
   - 检查内核参数是否正确（amd_iommu=on 和 iommu=on）

1. **AMDGPU黑名单未生效**
   - 检查modprobe配置文件中的blacklist amdgpu
   - 验证install amdgpu /bin/false是否正确配置

2. **VFIO模块未加载**
   - 检查模块配置文件
   - 验证设备ID是否正确
   - 注意：vfio_virqfd 在Talos Linux v1.11.5中可能不存在，应从配置中移除

3. **GPU设备不可见**
   - 检查PCI设备绑定
   - 验证VFIO驱动是否正确绑定

### 调试命令

```bash
# 检查内核参数（应该包含amd_iommu=on iommu=on）
talosctl -n 10.0.0.162 read /proc/cmdline

# 检查IOMMU状态
talosctl -n 10.0.0.162 read /sys/class/iommu/*/devices

# 检查PCI设备
talosctl -n 10.0.0.162 lspci -vnn | grep -A 10 -i vga

# 检查模块（确认amdgpu模块未被加载）
talosctl -n 10.0.0.162 read /proc/modules | grep -E "vfio|amdgpu"

# 检查modprobe配置
talosctl -n 10.0.0.162 read /etc/modprobe.d/vfio.conf

# 检查黑名单是否生效（应该没有amdgpu模块）
talosctl -n 10.0.0.162 lsmod | grep amdgpu
```

## 参考文档
- [AMD GPU Operator官方文档](https://instinct.docs.amd.com/projects/gpu-operator/en/main/)
- [Talos Linux文档](https://www.talos.dev/)
- [KubeVirt GPU配置](https://kubevirt.io/user-guide/virtual_machines/host-devices/)